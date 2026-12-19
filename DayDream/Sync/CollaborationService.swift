import Foundation
import Observation

@MainActor
protocol CollaborationServing: AnyObject {
    var connectionState: CollabConnectionState { get }
    var peers: [CollabPeer] { get }
    var presenceByUser: [String: CollabPresence] { get }
    var latestSequence: Int { get }
    var activeNotebookID: UUID? { get }
    var lastErrorMessage: String? { get }
    var statusLabel: String { get }
    var receivedOps: [DocumentOp] { get }
    var remoteOpHandler: ((DocumentOp) -> Void)? { get set }
    var currentPageIDProvider: (() -> UUID?)? { get set }

    func clearError()
    func joinNotebook(_ notebookID: UUID) async
    func leaveNotebook() async
    func submitOp(_ op: DocumentOp) async
    func refreshRoomStatus(notebookID: UUID) async -> CollabRoomStatus?
    func noteLocalPage(_ pageID: UUID?)
}

@Observable
@MainActor
final class CollaborationService: CollaborationServing {
    private let api: APIClient
    private let auth: AuthStore
    private let wsBaseURL: URL

    private(set) var connectionState: CollabConnectionState = .disconnected
    private(set) var peers: [CollabPeer] = []
    private(set) var presenceByUser: [String: CollabPresence] = [:]
    private(set) var latestSequence = 0
    private(set) var activeNotebookID: UUID?
    private(set) var lastErrorMessage: String?
    private(set) var receivedOps: [DocumentOp] = []

    var remoteOpHandler: ((DocumentOp) -> Void)?
    var currentPageIDProvider: (() -> UUID?)?

    private var webSocket: URLSessionWebSocketTask?
    private var session: URLSession?
    private var receiveTask: Task<Void, Never>?
    private var pingTask: Task<Void, Never>?
    private var presenceTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var seenOpIDs = Set<String>()
    private var outboundOpIDs = Set<String>()
    private var localPageID: UUID?
    private var shouldReconnect = false
    private var reconnectAttempt = 0
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(
        api: APIClient,
        auth: AuthStore,
        wsBaseURL: URL = URL(string: "ws://127.0.0.1:3000/collab")!
    ) {
        self.api = api
        self.auth = auth
        self.wsBaseURL = wsBaseURL
    }

    var statusLabel: String {
        switch connectionState {
        case .disconnected:
            return "Not in a room"
        case .connecting:
            return "Connecting…"
        case .connected:
            return "Connected"
        case .joined:
            let others = peers.filter { $0.userId != auth.session?.user.id }.count
            return others == 0
                ? "Live · just you"
                : "Live · \(others + 1) people"
        case .error:
            return lastErrorMessage ?? "Collaboration error"
        }
    }

    func clearError() {
        lastErrorMessage = nil
        if connectionState == .error {
            connectionState = activeNotebookID == nil ? .disconnected : .connected
        }
    }

    func noteLocalPage(_ pageID: UUID?) {
        localPageID = pageID
    }

    func joinNotebook(_ notebookID: UUID) async {
        guard auth.isSignedIn, auth.session?.accessToken != nil else {
            lastErrorMessage = "Sign in to join a collaboration room."
            connectionState = .error
            return
        }

        if activeNotebookID == notebookID, connectionState == .joined {
            return
        }

        shouldReconnect = true
        reconnectAttempt = 0
        await connect(to: notebookID, resetSequence: activeNotebookID != notebookID)
    }

    func leaveNotebook() async {
        shouldReconnect = false
        reconnectTask?.cancel()
        reconnectTask = nil
        if connectionState == .joined || connectionState == .connected {
            await sendEvent("leave", data: EmptyBody())
        }
        tearDownSocket(clearRoom: true)
        peers = []
        presenceByUser = [:]
        activeNotebookID = nil
        seenOpIDs.removeAll()
        outboundOpIDs.removeAll()
        connectionState = .disconnected
    }

    func submitOp(_ op: DocumentOp) async {
        guard connectionState == .joined, activeNotebookID != nil else { return }
        outboundOpIDs.insert(op.opId)
        seenOpIDs.insert(op.opId)
        await sendEvent("op", data: op)
    }

    func refreshRoomStatus(notebookID: UUID) async -> CollabRoomStatus? {
        do {
            return try await api.collabStatus(notebookID: notebookID)
        } catch {
            lastErrorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't load room status."
            return nil
        }
    }

    // MARK: - Connection

    private func connect(to notebookID: UUID, resetSequence: Bool) async {
        guard let token = auth.session?.accessToken else { return }

        tearDownSocket(clearRoom: false)
        connectionState = .connecting
        activeNotebookID = notebookID
        lastErrorMessage = nil
        if resetSequence {
            latestSequence = 0
            receivedOps = []
            seenOpIDs.removeAll()
        }

        var components = URLComponents(url: wsBaseURL, resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "token", value: token)]
        guard let url = components?.url else {
            connectionState = .error
            lastErrorMessage = "Invalid collab URL."
            return
        }

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        let session = URLSession(configuration: config)
        self.session = session
        let task = session.webSocketTask(with: url)
        webSocket = task
        task.resume()

        startReceiveLoop()
        startPingLoop()
        startPresenceLoop()

        try? await Task.sleep(for: .milliseconds(300))
        await sendEvent(
            "join",
            data: JoinBody(notebookId: notebookID.uuidString, afterSequence: latestSequence)
        )
    }

    private func scheduleReconnect() {
        guard shouldReconnect, let notebookID = activeNotebookID else { return }
        reconnectTask?.cancel()
        reconnectAttempt += 1
        let delay = min(pow(2.0, Double(min(reconnectAttempt, 5))), 30.0)
        connectionState = .connecting
        lastErrorMessage = "Reconnecting…"
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard let self, !Task.isCancelled, self.shouldReconnect else { return }
            await self.connect(to: notebookID, resetSequence: false)
        }
    }

    private func tearDownSocket(clearRoom: Bool) {
        receiveTask?.cancel()
        pingTask?.cancel()
        presenceTask?.cancel()
        receiveTask = nil
        pingTask = nil
        presenceTask = nil
        webSocket?.cancel(with: .goingAway, reason: nil)
        webSocket = nil
        session?.invalidateAndCancel()
        session = nil
        if clearRoom {
            // keep sequence for reconnect path when clearRoom is false
        }
    }

    private func startReceiveLoop() {
        receiveTask?.cancel()
        receiveTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                guard let socket = self.webSocket else { break }
                do {
                    let message = try await socket.receive()
                    await self.handle(message)
                } catch {
                    if !Task.isCancelled {
                        self.connectionState = .error
                        self.lastErrorMessage = "Collaboration socket closed."
                        self.scheduleReconnect()
                    }
                    break
                }
            }
        }
    }

    private func startPingLoop() {
        pingTask?.cancel()
        pingTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(25))
                guard !Task.isCancelled else { break }
                await self.sendEvent("ping", data: EmptyBody())
            }
        }
    }

    private func startPresenceLoop() {
        presenceTask?.cancel()
        presenceTask = Task { [weak self] in
            while let self, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled else { break }
                await self.sendPresence()
            }
        }
    }

    private func sendPresence() async {
        guard connectionState == .joined, let notebookID = activeNotebookID else { return }
        let pageID = localPageID ?? currentPageIDProvider?()
        let op = DocumentOp(
            documentId: notebookID.uuidString,
            kind: .presencePing,
            pageId: pageID?.uuidString,
            payload: [
                "pageId": pageID.map { .string($0.uuidString) } ?? .null
            ]
        )
        await sendEvent("op", data: op)
    }

    private func handle(_ message: URLSessionWebSocketTask.Message) async {
        let data: Data
        switch message {
        case .string(let text):
            guard let encoded = text.data(using: .utf8) else { return }
            data = encoded
        case .data(let raw):
            data = raw
        @unknown default:
            return
        }

        guard
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let event = root["event"] as? String
        else { return }

        let payloadData = Self.encodeJSONObject(root["data"] ?? [:])

        switch event {
        case "connected":
            connectionState = .connected
            reconnectAttempt = 0
        case "joined":
            if let joined = try? decoder.decode(JoinedPayload.self, from: payloadData) {
                peers = joined.peers
                latestSequence = joined.latestSequence
                connectionState = .joined
                reconnectAttempt = 0
                lastErrorMessage = nil
                for op in joined.ops {
                    ingest(op, fromReplay: true)
                }
                await sendPresence()
            }
        case "peers":
            if let payload = try? decoder.decode(PeersPayload.self, from: payloadData) {
                peers = payload.peers
                prunePresence()
            }
        case "op":
            if let payload = try? decoder.decode(OpPayload.self, from: payloadData) {
                ingest(payload.op, fromReplay: false)
            }
        case "presence":
            if let payload = try? decoder.decode(PresencePayload.self, from: payloadData) {
                presenceByUser[payload.userId] = CollabPresence(
                    userId: payload.userId,
                    displayName: payload.displayName ?? "Collaborator",
                    pageId: payload.pageId,
                    updatedAt: .now
                )
            }
        case "op.ack":
            if let ack = try? decoder.decode(OpAckPayload.self, from: payloadData) {
                latestSequence = max(latestSequence, ack.sequence)
                outboundOpIDs.remove(ack.opId)
            }
        case "error":
            if let payload = try? decoder.decode(ErrorPayload.self, from: payloadData) {
                lastErrorMessage = payload.message
                connectionState = .error
            }
        default:
            break
        }
    }

    private func ingest(_ op: DocumentOp, fromReplay: Bool) {
        if let sequence = op.sequence {
            latestSequence = max(latestSequence, sequence)
        }

        // Duplicate suppression (client + server idempotency).
        if seenOpIDs.contains(op.opId) || outboundOpIDs.contains(op.opId) {
            return
        }
        if let selfID = auth.session?.user.id, op.actorId == selfID, !fromReplay {
            seenOpIDs.insert(op.opId)
            return
        }

        seenOpIDs.insert(op.opId)
        receivedOps.append(op)
        trimReceivedOps()

        if op.kind == DocumentOpKind.presencePing.rawValue {
            let name = op.actorDisplayName ?? "Collaborator"
            if let actor = op.actorId {
                presenceByUser[actor] = CollabPresence(
                    userId: actor,
                    displayName: name,
                    pageId: op.pageId ?? op.payload["pageId"]?.stringValue,
                    updatedAt: .now
                )
            }
            return
        }

        remoteOpHandler?(op)
    }

    private func prunePresence() {
        let peerIDs = Set(peers.map(\.userId))
        presenceByUser = presenceByUser.filter { peerIDs.contains($0.key) }
    }

    private func trimReceivedOps() {
        if receivedOps.count > 300 {
            receivedOps = Array(receivedOps.suffix(300))
        }
        if seenOpIDs.count > 2000 {
            seenOpIDs = Set(receivedOps.map(\.opId))
        }
    }

    private func sendEvent<T: Encodable>(_ event: String, data: T) async {
        guard let webSocket else { return }
        do {
            let payloadData = try encoder.encode(data)
            let payloadJSON = try JSONSerialization.jsonObject(with: payloadData)
            let envelope: [String: Any] = ["event": event, "data": payloadJSON]
            let raw = try JSONSerialization.data(withJSONObject: envelope)
            guard let text = String(data: raw, encoding: .utf8) else { return }
            try await webSocket.send(.string(text))
        } catch {
            lastErrorMessage = "Couldn't send collaboration message."
            connectionState = .error
            scheduleReconnect()
        }
    }

    private static func encodeJSONObject(_ value: Any) -> Data {
        if JSONSerialization.isValidJSONObject(value),
           let data = try? JSONSerialization.data(withJSONObject: value) {
            return data
        }
        return Data("{}".utf8)
    }
}

private struct EmptyBody: Encodable {}

private struct JoinBody: Encodable {
    var notebookId: String
    var afterSequence: Int
}

private struct JoinedPayload: Decodable {
    var notebookId: String
    var role: String?
    var peers: [CollabPeer]
    var latestSequence: Int
    var ops: [DocumentOp]
}

private struct PeersPayload: Decodable {
    var notebookId: String
    var peers: [CollabPeer]
}

private struct OpPayload: Decodable {
    var op: DocumentOp
}

private struct PresencePayload: Decodable {
    var userId: String
    var displayName: String?
    var pageId: String?
}

private struct OpAckPayload: Decodable {
    var opId: String
    var sequence: Int
    var duplicate: Bool?
    var op: DocumentOp?
}

private struct ErrorPayload: Decodable {
    var message: String
}

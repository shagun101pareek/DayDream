import Foundation
import Observation

enum SyncStatus: String, Sendable {
    case idle
    case pending
    case syncing
    case offline
    case error
}

/// Cloud synchronization boundary — Day 9 upload queue + retries.
@MainActor
protocol SyncServing: AnyObject {
    var status: SyncStatus { get }
    var pendingCount: Int { get }
    var lastErrorMessage: String? { get }
    var lastSyncedAt: Date? { get }
    var statusLabel: String { get }

    func clearError()
    func enqueuePendingChange(documentID: UUID)
    func refreshPendingCount() async
    func processPendingOps() async
    func restoreFromCloud(notebookID: UUID) async
}

@Observable
@MainActor
final class SyncService: SyncServing {
    private let api: APIClient
    private let auth: AuthStore
    private let persistence: PersistenceServing
    private let library: NotebookLibraryStore

    private(set) var status: SyncStatus = .idle
    private(set) var pendingCount = 0
    private(set) var lastErrorMessage: String?
    private(set) var lastSyncedAt: Date?

    private var isProcessing = false
    private var processTask: Task<Void, Never>?

    private let maxRetries = 8

    init(
        api: APIClient,
        auth: AuthStore,
        persistence: PersistenceServing,
        library: NotebookLibraryStore
    ) {
        self.api = api
        self.auth = auth
        self.persistence = persistence
        self.library = library
    }

    var statusLabel: String {
        switch status {
        case .idle:
            if let lastSyncedAt {
                return "Synced · \(lastSyncedAt.formatted(date: .omitted, time: .shortened))"
            }
            return "Up to date"
        case .pending:
            return "\(pendingCount) change\(pendingCount == 1 ? "" : "s") waiting"
        case .syncing:
            return "Syncing…"
        case .offline:
            return "Offline — will retry"
        case .error:
            return lastErrorMessage ?? "Sync error"
        }
    }

    func clearError() {
        lastErrorMessage = nil
        if status == .error {
            status = pendingCount > 0 ? .pending : .idle
        }
    }

    func enqueuePendingChange(documentID: UUID) {
        Task { await enqueueAndMaybeFlush(documentID: documentID) }
    }

    func refreshPendingCount() async {
        do {
            pendingCount = try await persistence.pendingOpCount()
            if status != .syncing {
                status = pendingCount > 0 ? .pending : (auth.isSignedIn ? .idle : status)
            }
        } catch {
            // Keep previous count on read failure.
        }
    }

    func restoreFromCloud(notebookID: UUID) async {
        guard auth.isSignedIn else {
            lastErrorMessage = "Sign in to restore from cloud."
            status = .offline
            return
        }

        status = .syncing
        lastErrorMessage = nil
        do {
            let (data, _) = try await api.downloadDocument(notebookID: notebookID)
            var document = try DocumentCodec.decode(from: data)
            document.id = NotebookID(notebookID)
            try DocumentCodec.migrateIfNeeded(&document)
            try await persistence.saveDocument(document)

            var snapshot = try await persistence.loadLibrary()
            if let index = snapshot.notebooks.firstIndex(where: { $0.id.rawValue == notebookID }) {
                snapshot.notebooks[index].title = document.title
                snapshot.notebooks[index].updatedAt = document.updatedAt
            } else {
                snapshot.notebooks.insert(
                    NotebookSummary(
                        id: NotebookID(notebookID),
                        title: document.title,
                        createdAt: document.createdAt,
                        updatedAt: document.updatedAt,
                        coverStyle: .lilac,
                        folderID: nil
                    ),
                    at: 0
                )
            }
            try await persistence.saveLibrary(snapshot)
            await library.load()
            lastSyncedAt = .now
            status = pendingCount > 0 ? .pending : .idle
        } catch {
            status = .error
            lastErrorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't restore from cloud."
        }
    }

    func processPendingOps() async {
        guard !isProcessing else { return }
        guard auth.isSignedIn else {
            status = pendingCount > 0 ? .pending : .offline
            lastErrorMessage = "Sign in to sync notebooks."
            return
        }

        isProcessing = true
        status = .syncing
        lastErrorMessage = nil
        defer { isProcessing = false }

        do {
            let due = try await persistence.fetchDuePendingOps(limit: 10, now: .now)
            if due.isEmpty {
                await refreshPendingCount()
                status = pendingCount > 0 ? .pending : .idle
                return
            }

            for op in due {
                do {
                    try await perform(op)
                    try await persistence.markPendingOpSucceeded(id: op.id)
                    lastSyncedAt = .now
                } catch let error as APIClientError {
                    if case .unauthorized = error {
                        auth.signOut()
                        status = .offline
                        lastErrorMessage = "Session expired — sign in again."
                        await refreshPendingCount()
                        return
                    }
                    try await scheduleRetry(op: op, message: error.localizedDescription)
                } catch let urlError as URLError {
                    try await scheduleRetry(
                        op: op,
                        message: "Offline — \(urlError.localizedDescription)"
                    )
                } catch {
                    let message = (error as? LocalizedError)?.errorDescription
                        ?? error.localizedDescription
                    try await scheduleRetry(op: op, message: message)
                }
            }

            await refreshPendingCount()
            if pendingCount == 0 {
                status = .idle
            } else if status != .error && status != .offline {
                status = .pending
            }
        } catch {
            status = .error
            lastErrorMessage = (error as? LocalizedError)?.errorDescription ?? "Sync failed."
            await refreshPendingCount()
        }
    }

    private func enqueueAndMaybeFlush(documentID: UUID) async {
        let op = PendingSyncOp(
            id: UUID(),
            documentID: documentID,
            opType: .uploadDocument,
            payload: "{}",
            createdAt: .now,
            retryCount: 0,
            lastError: nil,
            nextAttemptAt: .now
        )
        do {
            try await persistence.enqueuePendingOp(op)
            await refreshPendingCount()
            if status != .syncing {
                status = .pending
            }
            scheduleProcess()
        } catch {
            lastErrorMessage = "Couldn't queue sync."
            status = .error
        }
    }

    private func scheduleProcess() {
        processTask?.cancel()
        processTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            await self?.processPendingOps()
        }
    }

    private func perform(_ op: PendingSyncOp) async throws {
        switch op.opType {
        case .uploadDocument:
            let notebookID = NotebookID(op.documentID)
            guard let document = try await persistence.loadDocument(notebookID: notebookID) else {
                // Local notebook gone — drop op by treating as success.
                return
            }
            let cover = library.notebook(id: op.documentID)?.coverStyle.rawValue ?? "lilac"
            let data = try DocumentCodec.encode(document)
            let revision = Int(document.updatedAt.timeIntervalSince1970)
            _ = try await api.uploadDocument(
                notebookID: op.documentID,
                data: data,
                contentRevision: revision,
                title: document.title,
                coverStyle: cover
            )
        }
    }

    private func scheduleRetry(op: PendingSyncOp, message: String) async throws {
        let nextRetry = op.retryCount + 1
        if nextRetry >= maxRetries {
            status = .error
            lastErrorMessage = message
            try await persistence.markPendingOpFailed(
                id: op.id,
                error: message,
                retryCount: nextRetry,
                nextAttemptAt: Date().addingTimeInterval(60 * 30)
            )
            return
        }

        let delay = min(pow(2.0, Double(nextRetry)), 120.0)
        try await persistence.markPendingOpFailed(
            id: op.id,
            error: message,
            retryCount: nextRetry,
            nextAttemptAt: Date().addingTimeInterval(delay)
        )
        status = message.localizedCaseInsensitiveContains("offline")
            || message.localizedCaseInsensitiveContains("network")
            ? .offline
            : .pending
        lastErrorMessage = message
    }
}

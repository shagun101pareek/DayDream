import Foundation
import Observation
import Security

enum CloudConnectionState: String, Sendable {
    case unknown
    case reachable
    case unreachable
    case signedIn
}

@Observable
@MainActor
final class AuthStore {
    private let api: APIClient
    private let serverHost: String
    private let sessionKey = "daydream.auth.session"

    private(set) var session: AuthSession?
    private(set) var connectionState: CloudConnectionState = .unknown
    private(set) var lastErrorMessage: String?
    private(set) var isBusy = false
    private(set) var remoteNotebookCount: Int?
    private(set) var remoteNotebooks: [APINotebook] = []

    init(
        api: APIClient = APIClient(),
        serverHost: String = ServerEnvironment.current.displayHost
    ) {
        self.api = api
        self.serverHost = serverHost
        if let saved = Self.loadSession(key: sessionKey) {
            session = saved
            Task { await api.setSession(saved) }
            connectionState = .signedIn
        }
    }

    var isSignedIn: Bool { session != nil }

    var statusLabel: String {
        switch connectionState {
        case .unknown: "Not checked"
        case .reachable: "API reachable"
        case .unreachable: "API offline"
        case .signedIn: "Signed in"
        }
    }

    func clearError() {
        lastErrorMessage = nil
    }

    func checkHealth() async {
        do {
            _ = try await api.health()
            if session == nil {
                connectionState = .reachable
            } else {
                connectionState = .signedIn
            }
            lastErrorMessage = nil
        } catch {
            connectionState = .unreachable
            lastErrorMessage = "Can't reach the DayDream API at \(serverHost)."
        }
    }

    func register(email: String, password: String, displayName: String) async {
        await runAuth {
            let session = try await api.register(
                email: email,
                password: password,
                displayName: displayName
            )
            self.session = session
            self.connectionState = .signedIn
            Self.saveSession(session, key: sessionKey)
        }
    }

    func login(email: String, password: String) async {
        await runAuth {
            let session = try await api.login(email: email, password: password)
            self.session = session
            self.connectionState = .signedIn
            Self.saveSession(session, key: sessionKey)
        }
    }

    func signOut() {
        session = nil
        remoteNotebookCount = nil
        remoteNotebooks = []
        connectionState = .reachable
        Task { await api.setSession(nil) }
        Self.clearSession(key: sessionKey)
    }

    func refreshAccount() async {
        guard session != nil else { return }
        await runAuth {
            let user = try await api.me()
            if var current = session {
                current.user = user
                session = current
                Self.saveSession(current, key: sessionKey)
            }
            let notebooks = try await api.listNotebooks()
            remoteNotebooks = notebooks
            remoteNotebookCount = notebooks.count
            connectionState = .signedIn
        }
    }

    private func runAuth(_ work: () async throws -> Void) async {
        isBusy = true
        lastErrorMessage = nil
        defer { isBusy = false }
        do {
            try await work()
        } catch {
            lastErrorMessage = (error as? LocalizedError)?.errorDescription ?? "Request failed."
            if case APIClientError.unauthorized = error {
                signOut()
            }
        }
    }

    private static func saveSession(_ session: AuthSession, key: String) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.daydream.notebook",
        ]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        SecItemAdd(add as CFDictionary, nil)
    }

    private static func loadSession(key: String) -> AuthSession? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.daydream.notebook",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return try? JSONDecoder().decode(AuthSession.self, from: data)
    }

    private static func clearSession(key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrAccount as String: key,
            kSecAttrService as String: "com.daydream.notebook",
        ]
        SecItemDelete(query as CFDictionary)
    }
}

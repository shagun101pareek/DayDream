import Foundation

enum APIClientError: Error, LocalizedError {
    case invalidURL
    case invalidResponse
    case httpStatus(Int, String?)
    case decodingFailed
    case unauthorized

    var errorDescription: String? {
        switch self {
        case .invalidURL: "Invalid API URL."
        case .invalidResponse: "Unexpected server response."
        case .httpStatus(let code, let body):
            body?.isEmpty == false ? "HTTP \(code): \(body!)" : "HTTP \(code)"
        case .decodingFailed: "Couldn't decode the server response."
        case .unauthorized: "Sign in required."
        }
    }
}

struct APIConfiguration: Sendable {
    /// iOS Simulator reaches the Mac host at localhost.
    var baseURL: URL

    static let simulatorDefault = APIConfiguration(
        baseURL: URL(string: "http://127.0.0.1:3000/api/v1")!
    )
}

struct AuthSession: Codable, Sendable {
    var user: APIUser
    var accessToken: String
    var refreshToken: String
    var tokenType: String
    var expiresIn: String
}

struct APIUser: Codable, Sendable, Identifiable {
    var id: String
    var email: String
    var displayName: String
}

struct HealthResponse: Codable, Sendable {
    var status: String
    var service: String
    var time: String
}

struct APINotebook: Codable, Sendable, Identifiable {
    var id: String
    var title: String
    var coverStyle: String
    var createdAt: Date
    var updatedAt: Date
    var count: PageCount?

    enum CodingKeys: String, CodingKey {
        case id, title, coverStyle, createdAt, updatedAt
        case count = "_count"
    }

    struct PageCount: Codable, Sendable {
        var pages: Int
    }
}

struct DocumentSyncStatus: Codable, Sendable {
    var notebookId: String
    var hasSnapshot: Bool?
    var contentRevision: Int
    var byteSize: Int
    var checksumSha256: String?
    var contentType: String?
    var objectKey: String?
    var updatedAt: Date?
}

actor APIClient {
    private let configuration: APIConfiguration
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    private var accessToken: String?
    private var refreshToken: String?

    init(configuration: APIConfiguration = .simulatorDefault) {
        self.configuration = configuration
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        self.session = URLSession(configuration: config)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder

        let encoder = JSONEncoder()
        self.encoder = encoder
    }

    func setSession(_ session: AuthSession?) {
        accessToken = session?.accessToken
        refreshToken = session?.refreshToken
    }

    func health() async throws -> HealthResponse {
        try await request(path: "health", method: "GET", authorized: false)
    }

    func register(email: String, password: String, displayName: String) async throws -> AuthSession {
        let body = RegisterBody(email: email, password: password, displayName: displayName)
        let session: AuthSession = try await request(
            path: "auth/register",
            method: "POST",
            body: body,
            authorized: false
        )
        setSession(session)
        return session
    }

    func login(email: String, password: String) async throws -> AuthSession {
        let body = LoginBody(email: email, password: password)
        let session: AuthSession = try await request(
            path: "auth/login",
            method: "POST",
            body: body,
            authorized: false
        )
        setSession(session)
        return session
    }

    func me() async throws -> APIUser {
        try await request(path: "auth/me", method: "GET", authorized: true)
    }

    func listNotebooks() async throws -> [APINotebook] {
        try await request(path: "notebooks", method: "GET", authorized: true)
    }

    func collabStatus(notebookID: UUID) async throws -> CollabRoomStatus {
        try await request(
            path: "collab/notebooks/\(notebookID.uuidString)",
            method: "GET",
            authorized: true
        )
    }

    func collabOps(notebookID: UUID, afterSequence: Int = 0) async throws -> CollabOpsResponse {
        try await request(
            path: "collab/notebooks/\(notebookID.uuidString)/ops?afterSequence=\(afterSequence)",
            method: "GET",
            authorized: true
        )
    }

    func syncStatus(notebookID: UUID) async throws -> DocumentSyncStatus {
        try await request(
            path: "sync/notebooks/\(notebookID.uuidString)",
            method: "GET",
            authorized: true
        )
    }

    func uploadDocument(
        notebookID: UUID,
        data: Data,
        contentRevision: Int,
        title: String,
        coverStyle: String
    ) async throws -> DocumentSyncStatus {
        guard let url = URL(
            string: "sync/notebooks/\(notebookID.uuidString)/document",
            relativeTo: configuration.baseURL
        ) else {
            throw APIClientError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(String(contentRevision), forHTTPHeaderField: "X-Content-Revision")
        request.setValue(
            title.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? title,
            forHTTPHeaderField: "X-Notebook-Title"
        )
        request.setValue(
            coverStyle.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? coverStyle,
            forHTTPHeaderField: "X-Notebook-Cover"
        )
        request.httpBody = data

        guard let accessToken else { throw APIClientError.unauthorized }
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let (responseData, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = String(data: responseData, encoding: .utf8)
            if http.statusCode == 401 { throw APIClientError.unauthorized }
            throw APIClientError.httpStatus(http.statusCode, message)
        }

        do {
            return try decoder.decode(DocumentSyncStatus.self, from: responseData)
        } catch {
            throw APIClientError.decodingFailed
        }
    }

    func downloadDocument(notebookID: UUID) async throws -> (Data, DocumentSyncStatus?) {
        guard let url = URL(
            string: "sync/notebooks/\(notebookID.uuidString)/document",
            relativeTo: configuration.baseURL
        ) else {
            throw APIClientError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        guard let accessToken else { throw APIClientError.unauthorized }
        request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8)
            if http.statusCode == 401 { throw APIClientError.unauthorized }
            throw APIClientError.httpStatus(http.statusCode, message)
        }

        let revision = http.value(forHTTPHeaderField: "X-Content-Revision").flatMap(Int.init) ?? 0
        let checksum = http.value(forHTTPHeaderField: "X-Checksum-Sha256")
        let updatedAt = http.value(forHTTPHeaderField: "X-Updated-At").flatMap {
            ISO8601DateFormatter().date(from: $0)
        }
        let meta = DocumentSyncStatus(
            notebookId: notebookID.uuidString,
            hasSnapshot: true,
            contentRevision: revision,
            byteSize: data.count,
            checksumSha256: checksum,
            contentType: http.value(forHTTPHeaderField: "Content-Type"),
            objectKey: nil,
            updatedAt: updatedAt
        )
        return (data, meta)
    }

    private struct RegisterBody: Encodable {
        var email: String
        var password: String
        var displayName: String
    }

    private struct LoginBody: Encodable {
        var email: String
        var password: String
    }

    private func request<T: Decodable>(
        path: String,
        method: String,
        body: (any Encodable)? = nil,
        authorized: Bool
    ) async throws -> T {
        guard let url = URL(string: path, relativeTo: configuration.baseURL) else {
            throw APIClientError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if let body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try encoder.encode(AnyEncodable(body))
        }

        if authorized {
            guard let accessToken else { throw APIClientError.unauthorized }
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8)
            if http.statusCode == 401 {
                throw APIClientError.unauthorized
            }
            throw APIClientError.httpStatus(http.statusCode, message)
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIClientError.decodingFailed
        }
    }
}

private struct AnyEncodable: Encodable {
    private let encodeFunc: (Encoder) throws -> Void

    init(_ value: any Encodable) {
        encodeFunc = value.encode
    }

    func encode(to encoder: Encoder) throws {
        try encodeFunc(encoder)
    }
}

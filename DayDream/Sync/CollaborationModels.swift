import Foundation

/// Platform-independent collaboration operation kinds (ADR-005).
enum DocumentOpKind: String, Codable, Sendable {
    case pageAdd = "page.add"
    case pageDelete = "page.delete"
    case pageReorder = "page.reorder"
    case drawingReplace = "drawing.replace"
    case docMeta = "doc.meta"
    case presencePing = "presence.ping"
}

struct DocumentOp: Codable, Sendable, Identifiable, Hashable {
    var opId: String
    var documentId: String
    var actorId: String?
    var actorDisplayName: String?
    var kind: String
    var pageId: String?
    var payload: [String: JSONValue]
    var sequence: Int?
    var createdAt: String?
    var clientTime: String?

    var id: String { opId }

    init(
        opId: String = UUID().uuidString,
        documentId: String,
        actorId: String? = nil,
        actorDisplayName: String? = nil,
        kind: DocumentOpKind,
        pageId: String? = nil,
        payload: [String: JSONValue] = [:],
        sequence: Int? = nil,
        createdAt: String? = nil,
        clientTime: String? = ISO8601DateFormatter().string(from: .now)
    ) {
        self.opId = opId
        self.documentId = documentId
        self.actorId = actorId
        self.actorDisplayName = actorDisplayName
        self.kind = kind.rawValue
        self.pageId = pageId
        self.payload = payload
        self.sequence = sequence
        self.createdAt = createdAt
        self.clientTime = clientTime
    }
}

struct CollabPeer: Codable, Sendable, Identifiable, Hashable {
    var userId: String
    var displayName: String
    var role: String

    var id: String { userId }
}

/// Live presence for a collaborator (ephemeral — not in the op log).
struct CollabPresence: Sendable, Identifiable, Hashable {
    var userId: String
    var displayName: String
    var pageId: String?
    var updatedAt: Date

    var id: String { userId }
}

extension JSONValue {
    var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    var numberValue: Double? {
        if case .number(let value) = self { return value }
        return nil
    }
}

struct CollabRoomStatus: Codable, Sendable {
    var notebookId: String
    var latestSequence: Int
    var opCount: Int?
    var connectedClients: Int?
    var peers: [CollabPeer]?
}

struct CollabOpsResponse: Codable, Sendable {
    var notebookId: String
    var latestSequence: Int
    var ops: [DocumentOp]
}

/// Minimal JSON value for op payloads without PencilKit types.
enum JSONValue: Codable, Sendable, Hashable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case object([String: JSONValue])
    case array([JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            self = .null
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }
}

enum CollabConnectionState: String, Sendable {
    case disconnected
    case connecting
    case connected
    case joined
    case error
}

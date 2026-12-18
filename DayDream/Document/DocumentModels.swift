import Foundation

/// Platform-independent document identifiers and shapes.
/// Full serialization and page model expand on Day 5.

struct NotebookID: Hashable, Codable, Sendable {
    let rawValue: UUID

    init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}

struct PageID: Hashable, Codable, Sendable {
    let rawValue: UUID

    init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}

struct DocumentVersion: Hashable, Codable, Sendable {
    var major: Int
    var minor: Int

    static let current = DocumentVersion(major: 1, minor: 0)
}

/// Lightweight notebook metadata used by the library (expanded Day 2 / Day 5).
struct NotebookSummary: Identifiable, Hashable, Codable, Sendable {
    var id: NotebookID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var coverStyle: String

    var identity: UUID { id.rawValue }
}

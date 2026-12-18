import Foundation

enum SyncStatus: String, Sendable {
    case idle
    case pending
    case syncing
    case offline
    case error
}

/// Cloud synchronization boundary. Upload/download queue arrives Day 9.
@MainActor
protocol SyncServing: AnyObject {
    var status: SyncStatus { get }
    func enqueuePendingChange(documentID: UUID)
}

@MainActor
final class SyncService: SyncServing {
    private(set) var status: SyncStatus = .idle
    private var pendingDocumentIDs: Set<UUID> = []

    func enqueuePendingChange(documentID: UUID) {
        pendingDocumentIDs.insert(documentID)
        status = .pending
    }
}

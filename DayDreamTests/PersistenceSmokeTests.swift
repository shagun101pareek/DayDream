import XCTest
@testable import DayDream

final class PersistenceSmokeTests: XCTestCase {
    func testTempStoreCreatesAndSearches() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("DayDream-Tests-\(UUID().uuidString)", isDirectory: true)
        let store = try LocalPersistenceService(rootDirectory: root)

        var snapshot = LibrarySnapshot.empty
        let notebook = NotebookSummary(title: "Lavender Notes", coverStyle: .lilac)
        snapshot.notebooks = [notebook]
        try await store.saveLibrary(snapshot)

        let document = NotebookDocument.createNew(notebookID: notebook.id, title: notebook.title)
        try await store.saveDocument(document)

        let hits = try await store.searchLibrary(query: "lavender")
        XCTAssertTrue(hits.contains(where: { $0.kind == .notebook && $0.notebookID == notebook.id.rawValue }))

        let stats = try await store.notebookPageStats()
        XCTAssertEqual(stats[notebook.id.rawValue]?.pageCount, 1)

        let report = try await store.verifyIntegrity()
        XCTAssertTrue(report.ok)
        XCTAssertEqual(report.notebookCount, 1)
        XCTAssertEqual(report.pageCount, 1)

        try? FileManager.default.removeItem(at: root)
    }

    func testPendingOpsCoalesceUploads() async throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("DayDream-Ops-\(UUID().uuidString)", isDirectory: true)
        let store = try LocalPersistenceService(rootDirectory: root)
        let documentID = UUID()

        try await store.enqueuePendingOp(
            PendingSyncOp(
                id: UUID(),
                documentID: documentID,
                opType: .uploadDocument,
                payload: "{}",
                createdAt: .now,
                retryCount: 0,
                lastError: nil,
                nextAttemptAt: .now
            )
        )
        try await store.enqueuePendingOp(
            PendingSyncOp(
                id: UUID(),
                documentID: documentID,
                opType: .uploadDocument,
                payload: "{}",
                createdAt: .now,
                retryCount: 0,
                lastError: nil,
                nextAttemptAt: .now
            )
        )

        let count = try await store.pendingOpCount()
        XCTAssertEqual(count, 1)
        try? FileManager.default.removeItem(at: root)
    }
}

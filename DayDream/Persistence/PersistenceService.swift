import Foundation

/// Local persistence boundary. SQLite / file storage implementation arrives Day 6.
protocol PersistenceServing: AnyObject {
    func loadNotebookSummaries() async throws -> [NotebookSummary]
    func saveNotebookSummary(_ notebook: NotebookSummary) async throws
}

actor LocalPersistenceService: PersistenceServing {
    private var cache: [NotebookSummary] = []

    func loadNotebookSummaries() async throws -> [NotebookSummary] {
        cache.sorted { $0.updatedAt > $1.updatedAt }
    }

    func saveNotebookSummary(_ notebook: NotebookSummary) async throws {
        if let index = cache.firstIndex(where: { $0.id == notebook.id }) {
            cache[index] = notebook
        } else {
            cache.append(notebook)
        }
    }
}

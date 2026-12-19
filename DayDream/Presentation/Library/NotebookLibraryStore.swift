import Foundation
import Observation

enum LibraryBrowseScope: Hashable, Sendable {
    case all
    case unfiled
    case favorites
    case folder(FolderID)
}

enum LibrarySort: String, CaseIterable, Identifiable, Sendable {
    case updatedNewest
    case updatedOldest
    case titleAZ
    case titleZA
    case createdNewest

    var id: String { rawValue }

    var label: String {
        switch self {
        case .updatedNewest: "Recently updated"
        case .updatedOldest: "Least recently updated"
        case .titleAZ: "Title A–Z"
        case .titleZA: "Title Z–A"
        case .createdNewest: "Newest created"
        }
    }
}

@Observable
@MainActor
final class NotebookLibraryStore {
    private let persistence: PersistenceServing
    private let favoritesKey = "daydream.library.favorites"

    private(set) var notebooks: [NotebookSummary] = []
    private(set) var folders: [FolderSummary] = []
    private(set) var isLoading = false
    private(set) var lastErrorMessage: String?
    private(set) var pageStats: [UUID: NotebookPageStats] = [:]
    private(set) var searchHits: [LibrarySearchHit] = []
    private(set) var favoriteIDs: Set<UUID> = []

    var browseScope: LibraryBrowseScope = .all
    var sort: LibrarySort = .updatedNewest
    var searchQuery = ""

    init(persistence: PersistenceServing) {
        self.persistence = persistence
        favoriteIDs = Self.loadFavorites(key: favoritesKey)
    }

    var sortedFolders: [FolderSummary] {
        folders.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    var visibleNotebooks: [NotebookSummary] {
        let filtered: [NotebookSummary]
        switch browseScope {
        case .all:
            filtered = notebooks
        case .unfiled:
            filtered = notebooks.filter { $0.folderID == nil }
        case .favorites:
            filtered = notebooks.filter { favoriteIDs.contains($0.id.rawValue) }
        case .folder(let folderID):
            filtered = notebooks.filter { $0.folderID == folderID }
        }

        let queried: [NotebookSummary]
        let needle = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if needle.isEmpty {
            queried = filtered
        } else {
            queried = filtered.filter {
                $0.title.localizedCaseInsensitiveContains(needle)
            }
        }

        return sortNotebooks(queried)
    }

    var isSearching: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var scopeTitle: String {
        if isSearching { return "Search" }
        switch browseScope {
        case .all:
            return "All Notebooks"
        case .unfiled:
            return "Unfiled"
        case .favorites:
            return "Favorites"
        case .folder(let id):
            return folders.first(where: { $0.id == id })?.name ?? "Folder"
        }
    }

    func notebook(id: UUID) -> NotebookSummary? {
        notebooks.first { $0.id.rawValue == id }
    }

    func isFavorite(_ id: NotebookID) -> Bool {
        favoriteIDs.contains(id.rawValue)
    }

    func toggleFavorite(_ id: NotebookID) {
        if favoriteIDs.contains(id.rawValue) {
            favoriteIDs.remove(id.rawValue)
        } else {
            favoriteIDs.insert(id.rawValue)
            DayDreamHaptics.success()
        }
        Self.saveFavorites(favoriteIDs, key: favoritesKey)
    }

    func clearError() {
        lastErrorMessage = nil
    }

    /// Folder to pre-select when creating a notebook from the current browse scope.
    func browseScopeFolderIDForCreate() -> FolderID? {
        if case .folder(let id) = browseScope { return id }
        return nil
    }

    func load() async {
        isLoading = true
        lastErrorMessage = nil
        defer { isLoading = false }

        do {
            let snapshot = try await persistence.loadLibrary()
            notebooks = snapshot.notebooks
            folders = snapshot.folders
            pageStats = try await persistence.notebookPageStats()
            await refreshSearchIfNeeded()
        } catch {
            lastErrorMessage = "Couldn't load your notebooks."
        }
    }

    func clearSearch() {
        searchQuery = ""
        searchHits = []
    }

    func refreshSearchIfNeeded() async {
        let needle = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard needle.count >= 1 else {
            searchHits = []
            return
        }
        do {
            searchHits = try await persistence.searchLibrary(query: needle)
        } catch {
            searchHits = []
        }
    }

    @discardableResult
    func createNotebook(title: String, coverStyle: NotebookCoverStyle, folderID: FolderID? = nil) async -> NotebookSummary? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedTitle = trimmed.isEmpty ? "Untitled Notebook" : trimmed
        let effectiveFolder = folderID ?? browseScopeFolderID()

        let notebook = NotebookSummary(
            title: resolvedTitle,
            coverStyle: coverStyle,
            folderID: effectiveFolder
        )
        notebooks.append(notebook)
        return await persist(returning: notebook)
    }

    func renameNotebook(id: NotebookID, title: String) async {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = notebooks.firstIndex(where: { $0.id == id }) else { return }
        notebooks[index].title = trimmed
        notebooks[index].updatedAt = .now
        await persist()

        if var document = try? await persistence.loadDocument(notebookID: id) {
            document.title = trimmed
            document.updatedAt = .now
            try? await persistence.saveDocument(document)
        }
    }

    func deleteNotebook(id: NotebookID) async {
        notebooks.removeAll { $0.id == id }
        favoriteIDs.remove(id.rawValue)
        Self.saveFavorites(favoriteIDs, key: favoritesKey)
        await persist()
        try? await persistence.deleteDocument(notebookID: id)
        ThumbnailCache.shared.invalidate(notebookID: id.rawValue)
        pageStats[id.rawValue] = nil
    }

    @discardableResult
    func duplicateNotebook(id: NotebookID) async -> NotebookSummary? {
        guard let original = notebooks.first(where: { $0.id == id }) else { return nil }
        let copy = NotebookSummary(
            title: "\(original.title) Copy",
            coverStyle: original.coverStyle,
            folderID: original.folderID
        )
        notebooks.append(copy)
        guard await persist(returning: copy) != nil else { return nil }

        if let source = try? await persistence.loadDocument(notebookID: original.id) {
            var duplicated = source
            duplicated.id = copy.id
            duplicated.title = copy.title
            duplicated.createdAt = copy.createdAt
            duplicated.updatedAt = copy.updatedAt
            duplicated.pages = source.sortedPages.enumerated().map { index, page in
                var pageCopy = page
                pageCopy.id = PageID()
                pageCopy.index = index
                pageCopy.createdAt = .now
                pageCopy.updatedAt = .now
                return pageCopy
            }
            try? await persistence.saveDocument(duplicated)
            pageStats[copy.id.rawValue] = NotebookPageStats(
                pageCount: duplicated.pages.count,
                hasInk: duplicated.pages.contains { !$0.drawing.isEmpty },
                hasPDF: duplicated.pages.contains(where: \.isPDFPage)
            )
        }

        return copy
    }

    func moveNotebook(id: NotebookID, to folderID: FolderID?) async {
        guard let index = notebooks.firstIndex(where: { $0.id == id }) else { return }
        notebooks[index].folderID = folderID
        notebooks[index].updatedAt = .now
        await persist()
    }

    @discardableResult
    func createFolder(name: String) async -> FolderSummary? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = trimmed.isEmpty ? "New Folder" : trimmed
        let folder = FolderSummary(
            id: FolderID(),
            name: resolved,
            createdAt: .now,
            updatedAt: .now
        )
        folders.append(folder)
        return await persist(returning: folder)
    }

    func renameFolder(id: FolderID, name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = folders.firstIndex(where: { $0.id == id }) else { return }
        folders[index].name = trimmed
        folders[index].updatedAt = .now
        await persist()
    }

    func deleteFolder(id: FolderID) async {
        for index in notebooks.indices where notebooks[index].folderID == id {
            notebooks[index].folderID = nil
            notebooks[index].updatedAt = .now
        }
        folders.removeAll { $0.id == id }
        if case .folder(let current) = browseScope, current == id {
            browseScope = .all
        }
        await persist()
    }

    private func sortNotebooks(_ notebooks: [NotebookSummary]) -> [NotebookSummary] {
        switch sort {
        case .updatedNewest:
            return notebooks.sorted { $0.updatedAt > $1.updatedAt }
        case .updatedOldest:
            return notebooks.sorted { $0.updatedAt < $1.updatedAt }
        case .titleAZ:
            return notebooks.sorted {
                $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
        case .titleZA:
            return notebooks.sorted {
                $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedDescending
            }
        case .createdNewest:
            return notebooks.sorted { $0.createdAt > $1.createdAt }
        }
    }

    private func browseScopeFolderID() -> FolderID? {
        if case .folder(let id) = browseScope {
            return id
        }
        return nil
    }

    @discardableResult
    private func persist(returning notebook: NotebookSummary) async -> NotebookSummary? {
        do {
            try await persistence.saveLibrary(LibrarySnapshot(notebooks: notebooks, folders: folders))
            lastErrorMessage = nil
            return notebook
        } catch {
            lastErrorMessage = "Couldn't save your notebooks."
            await reloadFromDiskQuietly()
            return nil
        }
    }

    @discardableResult
    private func persist(returning folder: FolderSummary) async -> FolderSummary? {
        do {
            try await persistence.saveLibrary(LibrarySnapshot(notebooks: notebooks, folders: folders))
            lastErrorMessage = nil
            return folder
        } catch {
            lastErrorMessage = "Couldn't save your folders."
            await reloadFromDiskQuietly()
            return nil
        }
    }

    private func persist() async {
        do {
            try await persistence.saveLibrary(LibrarySnapshot(notebooks: notebooks, folders: folders))
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "Couldn't save your library."
            await reloadFromDiskQuietly()
        }
    }

    private func reloadFromDiskQuietly() async {
        if let snapshot = try? await persistence.loadLibrary() {
            notebooks = snapshot.notebooks
            folders = snapshot.folders
        }
    }

    private static func loadFavorites(key: String) -> Set<UUID> {
        let raw = UserDefaults.standard.stringArray(forKey: key) ?? []
        return Set(raw.compactMap(UUID.init(uuidString:)))
    }

    private static func saveFavorites(_ ids: Set<UUID>, key: String) {
        UserDefaults.standard.set(ids.map(\.uuidString), forKey: key)
    }
}

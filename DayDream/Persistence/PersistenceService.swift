import Foundation

enum PendingOpType: String, Sendable {
    case uploadDocument = "upload_document"
}

struct PendingSyncOp: Sendable, Identifiable {
    var id: UUID
    var documentID: UUID
    var opType: PendingOpType
    var payload: String
    var createdAt: Date
    var retryCount: Int
    var lastError: String?
    var nextAttemptAt: Date
}

struct LibrarySearchHit: Sendable, Identifiable, Hashable {
    enum Kind: String, Sendable {
        case notebook
        case folder
        case page
    }

    var id: String
    var kind: Kind
    var title: String
    var subtitle: String
    var notebookID: UUID?
    var pageID: UUID?
    var pageIndex: Int?
    var folderID: UUID?
}

struct NotebookPageStats: Sendable, Hashable {
    var pageCount: Int
    var hasInk: Bool
    var hasPDF: Bool
}

/// Local persistence boundary — Day 6 uses SQLite (+ one-time JSON migration).
protocol PersistenceServing: AnyObject {
    func loadLibrary() async throws -> LibrarySnapshot
    func saveLibrary(_ snapshot: LibrarySnapshot) async throws
    func loadDocument(notebookID: NotebookID) async throws -> NotebookDocument?
    func saveDocument(_ document: NotebookDocument) async throws
    func deleteDocument(notebookID: NotebookID) async throws
    func verifyIntegrity() async throws -> PersistenceIntegrityReport
    func storePDF(notebookID: NotebookID, sourceURL: URL, filename: String) async throws -> PDFAssetRecord
    func pdfFileURL(for assetID: PDFAssetID) async throws -> URL?
    func enqueuePendingOp(_ op: PendingSyncOp) async throws
    func fetchDuePendingOps(limit: Int, now: Date) async throws -> [PendingSyncOp]
    func pendingOpCount() async throws -> Int
    func markPendingOpSucceeded(id: UUID) async throws
    func markPendingOpFailed(id: UUID, error: String, retryCount: Int, nextAttemptAt: Date) async throws
    func searchLibrary(query: String) async throws -> [LibrarySearchHit]
    func notebookPageStats() async throws -> [UUID: NotebookPageStats]
    func firstPage(notebookID: NotebookID) async throws -> PageDocument?
}

struct PersistenceIntegrityReport: Sendable {
    var notebookCount: Int
    var documentCount: Int
    var pageCount: Int
    var orphanPageCount: Int
    var ok: Bool { orphanPageCount == 0 }
}

actor LocalPersistenceService: PersistenceServing {
    private let rootDirectory: URL
    private let database: SQLiteDatabase
    private let libraryJSONURL: URL
    private let legacyDocumentsDirectory: URL

    private var libraryCache: LibrarySnapshot?
    private var documentCache: [UUID: NotebookDocument] = [:]
    private var didMigrateLegacy = false

    init(rootDirectory: URL? = nil) throws {
        let base: URL
        if let rootDirectory {
            base = rootDirectory
        } else {
            let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            base = support.appendingPathComponent("DayDream", isDirectory: true)
        }

        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        let dbURL = base.appendingPathComponent("daydream.sqlite")

        self.rootDirectory = base
        self.libraryJSONURL = base.appendingPathComponent("library.json")
        self.legacyDocumentsDirectory = base.appendingPathComponent("Documents", isDirectory: true)
        self.database = try SQLiteDatabase(path: dbURL.path)
        try DayDreamSchema.migrate(database)
    }

    /// Convenience for AppEnvironment — falls back to a temp DB if Application Support fails.
    static func makeDefault() -> LocalPersistenceService {
        do {
            return try LocalPersistenceService()
        } catch {
            let fallback = FileManager.default.temporaryDirectory
                .appendingPathComponent("DayDream-Fallback-\(UUID().uuidString)", isDirectory: true)
            do {
                return try LocalPersistenceService(rootDirectory: fallback)
            } catch {
                preconditionFailure("DayDream could not open a local SQLite store: \(error)")
            }
        }
    }

    func loadLibrary() async throws -> LibrarySnapshot {
        try migrateLegacyJSONIfNeeded()
        if let libraryCache {
            return libraryCache
        }

        let folderRows = try database.query(
            "SELECT id, name, created_at, updated_at FROM folders ORDER BY name COLLATE NOCASE;"
        )
        let folders: [FolderSummary] = folderRows.compactMap { row in
            guard let id = row.string(at: 0), let name = row.string(at: 1) else { return nil }
            return FolderSummary(
                id: FolderID(UUID(uuidString: id) ?? UUID()),
                name: name,
                createdAt: Date(timeIntervalSince1970: row.double(at: 2)),
                updatedAt: Date(timeIntervalSince1970: row.double(at: 3))
            )
        }

        let notebookRows = try database.query(
            """
            SELECT id, title, cover_style, folder_id, created_at, updated_at
            FROM notebooks
            ORDER BY updated_at DESC;
            """
        )
        let notebooks: [NotebookSummary] = notebookRows.compactMap { row in
            guard
                let id = row.string(at: 0),
                let title = row.string(at: 1),
                let cover = row.string(at: 2),
                let coverStyle = NotebookCoverStyle(rawValue: cover)
            else { return nil }

            let folderID = row.string(at: 3).flatMap { UUID(uuidString: $0) }.map(FolderID.init)
            return NotebookSummary(
                id: NotebookID(UUID(uuidString: id) ?? UUID()),
                title: title,
                createdAt: Date(timeIntervalSince1970: row.double(at: 4)),
                updatedAt: Date(timeIntervalSince1970: row.double(at: 5)),
                coverStyle: coverStyle,
                folderID: folderID
            )
        }

        let snapshot = LibrarySnapshot(notebooks: notebooks, folders: folders)
        libraryCache = snapshot
        return snapshot
    }

    func saveLibrary(_ snapshot: LibrarySnapshot) async throws {
        try migrateLegacyJSONIfNeeded()

        let keepNotebookIDs = Set(snapshot.notebooks.map { $0.id.rawValue.uuidString })
        let keepFolderIDs = Set(snapshot.folders.map { $0.id.rawValue.uuidString })

        try database.transaction {
            // Upsert only — never DELETE FROM notebooks wholesale (CASCADE would wipe drawings).
            for folder in snapshot.folders {
                try database.run(
                    """
                    INSERT INTO folders (id, name, created_at, updated_at)
                    VALUES (?, ?, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET
                        name = excluded.name,
                        updated_at = excluded.updated_at;
                    """
                ) { statement in
                    try SQLiteBinding.text(statement, 1, folder.id.rawValue.uuidString)
                    try SQLiteBinding.text(statement, 2, folder.name)
                    try SQLiteBinding.double(statement, 3, folder.createdAt.timeIntervalSince1970)
                    try SQLiteBinding.double(statement, 4, folder.updatedAt.timeIntervalSince1970)
                }
            }

            for notebook in snapshot.notebooks {
                try database.run(
                    """
                    INSERT INTO notebooks (id, title, cover_style, folder_id, created_at, updated_at)
                    VALUES (?, ?, ?, ?, ?, ?)
                    ON CONFLICT(id) DO UPDATE SET
                        title = excluded.title,
                        cover_style = excluded.cover_style,
                        folder_id = excluded.folder_id,
                        updated_at = excluded.updated_at;
                    """
                ) { statement in
                    try SQLiteBinding.text(statement, 1, notebook.id.rawValue.uuidString)
                    try SQLiteBinding.text(statement, 2, notebook.title)
                    try SQLiteBinding.text(statement, 3, notebook.coverStyle.rawValue)
                    if let folderID = notebook.folderID {
                        try SQLiteBinding.text(statement, 4, folderID.rawValue.uuidString)
                    } else {
                        try SQLiteBinding.null(statement, 4)
                    }
                    try SQLiteBinding.double(statement, 5, notebook.createdAt.timeIntervalSince1970)
                    try SQLiteBinding.double(statement, 6, notebook.updatedAt.timeIntervalSince1970)
                }
            }

            let existingNotebooks = try database.query("SELECT id FROM notebooks;")
            for row in existingNotebooks {
                guard let id = row.string(at: 0), !keepNotebookIDs.contains(id) else { continue }
                try database.run("DELETE FROM notebooks WHERE id = ?;") { statement in
                    try SQLiteBinding.text(statement, 1, id)
                }
                if let uuid = UUID(uuidString: id) {
                    documentCache.removeValue(forKey: uuid)
                }
            }

            let existingFolders = try database.query("SELECT id FROM folders;")
            for row in existingFolders {
                guard let id = row.string(at: 0), !keepFolderIDs.contains(id) else { continue }
                try database.run("DELETE FROM folders WHERE id = ?;") { statement in
                    try SQLiteBinding.text(statement, 1, id)
                }
            }
        }

        libraryCache = snapshot
    }

    func loadDocument(notebookID: NotebookID) async throws -> NotebookDocument? {
        try migrateLegacyJSONIfNeeded()
        if let cached = documentCache[notebookID.rawValue] {
            return cached
        }

        let docRows = try database.query(
            """
            SELECT schema_major, schema_minor, title, page_width, page_height, created_at, updated_at
            FROM documents
            WHERE notebook_id = ?;
            """
        ) { statement in
            try SQLiteBinding.text(statement, 1, notebookID.rawValue.uuidString)
        }

        guard let docRow = docRows.first else { return nil }

        let pageRows = try database.query(
            """
            SELECT id, page_index, width, height, background_style, background_color,
                   drawing_format, drawing_format_version, drawing_blob,
                   text_objects_json, image_objects_json,
                   pdf_asset_id, pdf_page_index,
                   created_at, updated_at
            FROM pages
            WHERE notebook_id = ?
            ORDER BY page_index ASC;
            """
        ) { statement in
            try SQLiteBinding.text(statement, 1, notebookID.rawValue.uuidString)
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        var pages: [PageDocument] = []
        pages.reserveCapacity(pageRows.count)
        for row in pageRows {
            guard
                let pageIDString = row.string(at: 0),
                let pageUUID = UUID(uuidString: pageIDString),
                let backgroundStyleRaw = row.string(at: 4),
                let backgroundStyle = PageBackgroundStyle(rawValue: backgroundStyleRaw),
                let backgroundColor = row.string(at: 5),
                let drawingFormat = row.string(at: 6),
                let textJSON = row.string(at: 9),
                let imageJSON = row.string(at: 10)
            else { continue }

            let textObjects = (try? decoder.decode([TextObject].self, from: Data(textJSON.utf8))) ?? []
            let imageObjects = (try? decoder.decode([ImageObject].self, from: Data(imageJSON.utf8))) ?? []

            var drawing = DrawingPayload(
                format: drawingFormat,
                formatVersion: row.int(at: 7),
                data: row.data(at: 8)
            )
            try DocumentCodec.validateDrawingPayload(&drawing)

            let pdfSource: PDFPageSource?
            if let assetString = row.string(at: 11),
               let assetUUID = UUID(uuidString: assetString) {
                pdfSource = PDFPageSource(
                    assetID: PDFAssetID(assetUUID),
                    pageIndex: row.int(at: 12)
                )
            } else {
                pdfSource = nil
            }

            pages.append(
                PageDocument(
                    id: PageID(pageUUID),
                    index: row.int(at: 1),
                    size: PageSize(width: row.double(at: 2), height: row.double(at: 3)),
                    background: PageBackground(style: backgroundStyle, colorHex: backgroundColor),
                    drawing: drawing,
                    textObjects: textObjects,
                    imageObjects: imageObjects,
                    pdfSource: pdfSource,
                    createdAt: Date(timeIntervalSince1970: row.double(at: 13)),
                    updatedAt: Date(timeIntervalSince1970: row.double(at: 14))
                )
            )
        }

        var document = NotebookDocument(
            id: notebookID,
            schemaVersion: DocumentVersion(major: docRow.int(at: 0), minor: docRow.int(at: 1)),
            title: docRow.string(at: 2) ?? "Untitled Notebook",
            pageSize: PageSize(width: docRow.double(at: 3), height: docRow.double(at: 4)),
            pages: pages,
            createdAt: Date(timeIntervalSince1970: docRow.double(at: 5)),
            updatedAt: Date(timeIntervalSince1970: docRow.double(at: 6))
        )
        try DocumentCodec.migrateIfNeeded(&document)
        document.reindexPages()
        documentCache[notebookID.rawValue] = document
        return document
    }

    func saveDocument(_ document: NotebookDocument) async throws {
        try migrateLegacyJSONIfNeeded()
        try ensureNotebookRowExists(for: document)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        try database.transaction {
            try database.run(
                """
                INSERT INTO documents (
                    notebook_id, schema_major, schema_minor, title,
                    page_width, page_height, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(notebook_id) DO UPDATE SET
                    schema_major = excluded.schema_major,
                    schema_minor = excluded.schema_minor,
                    title = excluded.title,
                    page_width = excluded.page_width,
                    page_height = excluded.page_height,
                    updated_at = excluded.updated_at;
                """
            ) { statement in
                try SQLiteBinding.text(statement, 1, document.id.rawValue.uuidString)
                try SQLiteBinding.int(statement, 2, document.schemaVersion.major)
                try SQLiteBinding.int(statement, 3, document.schemaVersion.minor)
                try SQLiteBinding.text(statement, 4, document.title)
                try SQLiteBinding.double(statement, 5, document.pageSize.width)
                try SQLiteBinding.double(statement, 6, document.pageSize.height)
                try SQLiteBinding.double(statement, 7, document.createdAt.timeIntervalSince1970)
                try SQLiteBinding.double(statement, 8, document.updatedAt.timeIntervalSince1970)
            }

            try database.run("DELETE FROM pages WHERE notebook_id = ?;") { statement in
                try SQLiteBinding.text(statement, 1, document.id.rawValue.uuidString)
            }

            for page in document.sortedPages {
                let textData = try encoder.encode(page.textObjects)
                let imageData = try encoder.encode(page.imageObjects)
                let textJSON = String(data: textData, encoding: .utf8) ?? "[]"
                let imageJSON = String(data: imageData, encoding: .utf8) ?? "[]"

                try database.run(
                    """
                    INSERT INTO pages (
                        id, notebook_id, page_index, width, height,
                        background_style, background_color,
                        drawing_format, drawing_format_version, drawing_blob,
                        text_objects_json, image_objects_json,
                        pdf_asset_id, pdf_page_index,
                        created_at, updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                    """
                ) { statement in
                    try SQLiteBinding.text(statement, 1, page.id.rawValue.uuidString)
                    try SQLiteBinding.text(statement, 2, document.id.rawValue.uuidString)
                    try SQLiteBinding.int(statement, 3, page.index)
                    try SQLiteBinding.double(statement, 4, page.size.width)
                    try SQLiteBinding.double(statement, 5, page.size.height)
                    try SQLiteBinding.text(statement, 6, page.background.style.rawValue)
                    try SQLiteBinding.text(statement, 7, page.background.colorHex)
                    try SQLiteBinding.text(statement, 8, page.drawing.format)
                    try SQLiteBinding.int(statement, 9, page.drawing.formatVersion)
                    try SQLiteBinding.blob(statement, 10, page.drawing.data)
                    try SQLiteBinding.text(statement, 11, textJSON)
                    try SQLiteBinding.text(statement, 12, imageJSON)
                    if let pdf = page.pdfSource {
                        try SQLiteBinding.text(statement, 13, pdf.assetID.rawValue.uuidString)
                        try SQLiteBinding.int(statement, 14, pdf.pageIndex)
                    } else {
                        try SQLiteBinding.null(statement, 13)
                        try SQLiteBinding.null(statement, 14)
                    }
                    try SQLiteBinding.double(statement, 15, page.createdAt.timeIntervalSince1970)
                    try SQLiteBinding.double(statement, 16, page.updatedAt.timeIntervalSince1970)
                }
            }

            try database.run(
                """
                UPDATE notebooks
                SET title = ?, updated_at = ?
                WHERE id = ?;
                """
            ) { statement in
                try SQLiteBinding.text(statement, 1, document.title)
                try SQLiteBinding.double(statement, 2, document.updatedAt.timeIntervalSince1970)
                try SQLiteBinding.text(statement, 3, document.id.rawValue.uuidString)
            }
        }

        documentCache[document.id.rawValue] = document
        if var library = libraryCache,
           let index = library.notebooks.firstIndex(where: { $0.id == document.id }) {
            library.notebooks[index].title = document.title
            library.notebooks[index].updatedAt = document.updatedAt
            libraryCache = library
        }
    }

    func deleteDocument(notebookID: NotebookID) async throws {
        try migrateLegacyJSONIfNeeded()
        documentCache.removeValue(forKey: notebookID.rawValue)

        let assetRows = try database.query(
            "SELECT id, relative_path FROM pdf_assets WHERE notebook_id = ?;"
        ) { statement in
            try SQLiteBinding.text(statement, 1, notebookID.rawValue.uuidString)
        }
        for row in assetRows {
            if let relative = row.string(at: 1) {
                let url = rootDirectory.appendingPathComponent(relative)
                try? FileManager.default.removeItem(at: url)
            }
        }
        try database.run("DELETE FROM pdf_assets WHERE notebook_id = ?;") { statement in
            try SQLiteBinding.text(statement, 1, notebookID.rawValue.uuidString)
        }
        try database.run("DELETE FROM documents WHERE notebook_id = ?;") { statement in
            try SQLiteBinding.text(statement, 1, notebookID.rawValue.uuidString)
        }
    }

    func storePDF(notebookID: NotebookID, sourceURL: URL, filename: String) async throws -> PDFAssetRecord {
        try migrateLegacyJSONIfNeeded()
        try ensureDirectoryExists(pdfDirectory)

        let accessing = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessing { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let pageCount = try PDFSupport.pageCount(at: sourceURL)
        let assetID = PDFAssetID()
        let relativePath = "PDFs/\(notebookID.rawValue.uuidString)/\(assetID.rawValue.uuidString).pdf"
        let destination = rootDirectory.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.copyItem(at: sourceURL, to: destination)

        let record = PDFAssetRecord(
            id: assetID,
            notebookID: notebookID,
            originalFilename: filename,
            relativePath: relativePath,
            pageCount: pageCount,
            createdAt: .now
        )

        try database.run(
            """
            INSERT INTO pdf_assets (id, notebook_id, original_filename, relative_path, page_count, created_at)
            VALUES (?, ?, ?, ?, ?, ?);
            """
        ) { statement in
            try SQLiteBinding.text(statement, 1, record.id.rawValue.uuidString)
            try SQLiteBinding.text(statement, 2, record.notebookID.rawValue.uuidString)
            try SQLiteBinding.text(statement, 3, record.originalFilename)
            try SQLiteBinding.text(statement, 4, record.relativePath)
            try SQLiteBinding.int(statement, 5, record.pageCount)
            try SQLiteBinding.double(statement, 6, record.createdAt.timeIntervalSince1970)
        }

        return record
    }

    func pdfFileURL(for assetID: PDFAssetID) async throws -> URL? {
        try migrateLegacyJSONIfNeeded()
        let rows = try database.query(
            "SELECT relative_path FROM pdf_assets WHERE id = ? LIMIT 1;"
        ) { statement in
            try SQLiteBinding.text(statement, 1, assetID.rawValue.uuidString)
        }
        guard let relative = rows.first?.string(at: 0) else { return nil }
        let url = rootDirectory.appendingPathComponent(relative)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    private var pdfDirectory: URL {
        rootDirectory.appendingPathComponent("PDFs", isDirectory: true)
    }

    func verifyIntegrity() async throws -> PersistenceIntegrityReport {
        try migrateLegacyJSONIfNeeded()
        let notebookCount = try database.scalarInt("SELECT COUNT(*) FROM notebooks;")
        let documentCount = try database.scalarInt("SELECT COUNT(*) FROM documents;")
        let pageCount = try database.scalarInt("SELECT COUNT(*) FROM pages;")
        let orphanPageCount = try database.scalarInt(
            """
            SELECT COUNT(*) FROM pages
            WHERE notebook_id NOT IN (SELECT notebook_id FROM documents);
            """
        )
        return PersistenceIntegrityReport(
            notebookCount: notebookCount,
            documentCount: documentCount,
            pageCount: pageCount,
            orphanPageCount: orphanPageCount
        )
    }

    func enqueuePendingOp(_ op: PendingSyncOp) async throws {
        try migrateLegacyJSONIfNeeded()
        // Coalesce: one pending upload per document.
        if op.opType == .uploadDocument {
            try database.run(
                "DELETE FROM pending_ops WHERE document_id = ? AND op_type = ?;"
            ) { statement in
                try SQLiteBinding.text(statement, 1, op.documentID.uuidString)
                try SQLiteBinding.text(statement, 2, op.opType.rawValue)
            }
        }

        try database.run(
            """
            INSERT INTO pending_ops (
                id, document_id, op_type, payload, created_at, retry_count, last_error, next_attempt_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?);
            """
        ) { statement in
            try SQLiteBinding.text(statement, 1, op.id.uuidString)
            try SQLiteBinding.text(statement, 2, op.documentID.uuidString)
            try SQLiteBinding.text(statement, 3, op.opType.rawValue)
            try SQLiteBinding.text(statement, 4, op.payload)
            try SQLiteBinding.double(statement, 5, op.createdAt.timeIntervalSince1970)
            try SQLiteBinding.int(statement, 6, op.retryCount)
            if let lastError = op.lastError {
                try SQLiteBinding.text(statement, 7, lastError)
            } else {
                try SQLiteBinding.null(statement, 7)
            }
            try SQLiteBinding.double(statement, 8, op.nextAttemptAt.timeIntervalSince1970)
        }
    }

    func fetchDuePendingOps(limit: Int, now: Date) async throws -> [PendingSyncOp] {
        try migrateLegacyJSONIfNeeded()
        let rows = try database.query(
            """
            SELECT id, document_id, op_type, payload, created_at, retry_count, last_error, next_attempt_at
            FROM pending_ops
            WHERE next_attempt_at <= ?
            ORDER BY created_at ASC
            LIMIT ?;
            """
        ) { statement in
            try SQLiteBinding.double(statement, 1, now.timeIntervalSince1970)
            try SQLiteBinding.int(statement, 2, limit)
        }

        return rows.compactMap { row in
            guard
                let idString = row.string(at: 0),
                let id = UUID(uuidString: idString),
                let documentString = row.string(at: 1),
                let documentID = UUID(uuidString: documentString),
                let opRaw = row.string(at: 2),
                let opType = PendingOpType(rawValue: opRaw),
                let payload = row.string(at: 3)
            else { return nil }

            return PendingSyncOp(
                id: id,
                documentID: documentID,
                opType: opType,
                payload: payload,
                createdAt: Date(timeIntervalSince1970: row.double(at: 4)),
                retryCount: row.int(at: 5),
                lastError: row.string(at: 6),
                nextAttemptAt: Date(timeIntervalSince1970: row.double(at: 7))
            )
        }
    }

    func pendingOpCount() async throws -> Int {
        try migrateLegacyJSONIfNeeded()
        return try database.scalarInt("SELECT COUNT(*) FROM pending_ops;")
    }

    func markPendingOpSucceeded(id: UUID) async throws {
        try migrateLegacyJSONIfNeeded()
        try database.run("DELETE FROM pending_ops WHERE id = ?;") { statement in
            try SQLiteBinding.text(statement, 1, id.uuidString)
        }
    }

    func markPendingOpFailed(
        id: UUID,
        error: String,
        retryCount: Int,
        nextAttemptAt: Date
    ) async throws {
        try migrateLegacyJSONIfNeeded()
        try database.run(
            """
            UPDATE pending_ops
            SET last_error = ?, retry_count = ?, next_attempt_at = ?
            WHERE id = ?;
            """
        ) { statement in
            try SQLiteBinding.text(statement, 1, error)
            try SQLiteBinding.int(statement, 2, retryCount)
            try SQLiteBinding.double(statement, 3, nextAttemptAt.timeIntervalSince1970)
            try SQLiteBinding.text(statement, 4, id.uuidString)
        }
    }

    func searchLibrary(query: String) async throws -> [LibrarySearchHit] {
        try migrateLegacyJSONIfNeeded()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 1 else { return [] }
        let like = "%\(trimmed)%"
        var hits: [LibrarySearchHit] = []

        let notebookRows = try database.query(
            """
            SELECT id, title, folder_id
            FROM notebooks
            WHERE title LIKE ? COLLATE NOCASE
            ORDER BY updated_at DESC
            LIMIT 40;
            """
        ) { statement in
            try SQLiteBinding.text(statement, 1, like)
        }
        for row in notebookRows {
            guard let idString = row.string(at: 0),
                  let id = UUID(uuidString: idString),
                  let title = row.string(at: 1) else { continue }
            let folderID = row.string(at: 2).flatMap(UUID.init(uuidString:))
            hits.append(
                LibrarySearchHit(
                    id: "notebook-\(id.uuidString)",
                    kind: .notebook,
                    title: title,
                    subtitle: folderID == nil ? "Notebook" : "Notebook in folder",
                    notebookID: id,
                    pageID: nil,
                    pageIndex: nil,
                    folderID: folderID
                )
            )
        }

        let folderRows = try database.query(
            """
            SELECT id, name
            FROM folders
            WHERE name LIKE ? COLLATE NOCASE
            ORDER BY name COLLATE NOCASE
            LIMIT 20;
            """
        ) { statement in
            try SQLiteBinding.text(statement, 1, like)
        }
        for row in folderRows {
            guard let idString = row.string(at: 0),
                  let id = UUID(uuidString: idString),
                  let name = row.string(at: 1) else { continue }
            hits.append(
                LibrarySearchHit(
                    id: "folder-\(id.uuidString)",
                    kind: .folder,
                    title: name,
                    subtitle: "Folder",
                    notebookID: nil,
                    pageID: nil,
                    pageIndex: nil,
                    folderID: id
                )
            )
        }

        let pageRows = try database.query(
            """
            SELECT p.id, p.notebook_id, p.page_index, n.title, p.text_objects_json
            FROM pages p
            JOIN notebooks n ON n.id = p.notebook_id
            WHERE n.title LIKE ? COLLATE NOCASE
               OR p.text_objects_json LIKE ? COLLATE NOCASE
            ORDER BY p.updated_at DESC
            LIMIT 40;
            """
        ) { statement in
            try SQLiteBinding.text(statement, 1, like)
            try SQLiteBinding.text(statement, 2, like)
        }
        for row in pageRows {
            guard
                let pageString = row.string(at: 0),
                let pageID = UUID(uuidString: pageString),
                let notebookString = row.string(at: 1),
                let notebookID = UUID(uuidString: notebookString),
                let notebookTitle = row.string(at: 3)
            else { continue }
            let pageIndex = row.int(at: 2)
            hits.append(
                LibrarySearchHit(
                    id: "page-\(pageID.uuidString)",
                    kind: .page,
                    title: "Page \(pageIndex + 1)",
                    subtitle: notebookTitle,
                    notebookID: notebookID,
                    pageID: pageID,
                    pageIndex: pageIndex,
                    folderID: nil
                )
            )
        }

        return hits
    }

    func notebookPageStats() async throws -> [UUID: NotebookPageStats] {
        try migrateLegacyJSONIfNeeded()
        let rows = try database.query(
            """
            SELECT notebook_id,
                   COUNT(*) AS page_count,
                   SUM(CASE WHEN length(drawing_blob) > 0 THEN 1 ELSE 0 END) AS ink_pages,
                   SUM(CASE WHEN pdf_asset_id IS NOT NULL THEN 1 ELSE 0 END) AS pdf_pages
            FROM pages
            GROUP BY notebook_id;
            """
        )
        var stats: [UUID: NotebookPageStats] = [:]
        for row in rows {
            guard let idString = row.string(at: 0),
                  let id = UUID(uuidString: idString) else { continue }
            stats[id] = NotebookPageStats(
                pageCount: row.int(at: 1),
                hasInk: row.int(at: 2) > 0,
                hasPDF: row.int(at: 3) > 0
            )
        }
        return stats
    }

    func firstPage(notebookID: NotebookID) async throws -> PageDocument? {
        let document = try await loadDocument(notebookID: notebookID)
        return document?.sortedPages.first
    }

    // MARK: - Private

    private func ensureNotebookRowExists(for document: NotebookDocument) throws {
        let rows = try database.query(
            "SELECT id FROM notebooks WHERE id = ? LIMIT 1;"
        ) { statement in
            try SQLiteBinding.text(statement, 1, document.id.rawValue.uuidString)
        }
        guard rows.isEmpty else { return }

        try database.run(
            """
            INSERT INTO notebooks (id, title, cover_style, folder_id, created_at, updated_at)
            VALUES (?, ?, ?, NULL, ?, ?);
            """
        ) { statement in
            try SQLiteBinding.text(statement, 1, document.id.rawValue.uuidString)
            try SQLiteBinding.text(statement, 2, document.title)
            try SQLiteBinding.text(statement, 3, NotebookCoverStyle.lilac.rawValue)
            try SQLiteBinding.double(statement, 4, document.createdAt.timeIntervalSince1970)
            try SQLiteBinding.double(statement, 5, document.updatedAt.timeIntervalSince1970)
        }
    }

    private func migrateLegacyJSONIfNeeded() throws {
        guard !didMigrateLegacy else { return }
        didMigrateLegacy = true

        if try database.scalarString("SELECT value FROM meta WHERE key = 'migrated_json_v1';") == "1" {
            return
        }

        let hasNotebooks = try database.scalarInt("SELECT COUNT(*) FROM notebooks;") > 0
        let libraryExists = FileManager.default.fileExists(atPath: libraryJSONURL.path)
        let legacyDocs = legacyDocumentURLs()

        guard !hasNotebooks, libraryExists || !legacyDocs.isEmpty else {
            try setMeta(key: "migrated_json_v1", value: "1")
            return
        }

        var snapshot = LibrarySnapshot.empty
        if libraryExists {
            let data = try Data(contentsOf: libraryJSONURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            snapshot = try decoder.decode(LibrarySnapshot.self, from: data)
        }

        try database.transaction {
            for folder in snapshot.folders {
                try database.run(
                    """
                    INSERT OR REPLACE INTO folders (id, name, created_at, updated_at)
                    VALUES (?, ?, ?, ?);
                    """
                ) { statement in
                    try SQLiteBinding.text(statement, 1, folder.id.rawValue.uuidString)
                    try SQLiteBinding.text(statement, 2, folder.name)
                    try SQLiteBinding.double(statement, 3, folder.createdAt.timeIntervalSince1970)
                    try SQLiteBinding.double(statement, 4, folder.updatedAt.timeIntervalSince1970)
                }
            }

            for notebook in snapshot.notebooks {
                try database.run(
                    """
                    INSERT OR REPLACE INTO notebooks (id, title, cover_style, folder_id, created_at, updated_at)
                    VALUES (?, ?, ?, ?, ?, ?);
                    """
                ) { statement in
                    try SQLiteBinding.text(statement, 1, notebook.id.rawValue.uuidString)
                    try SQLiteBinding.text(statement, 2, notebook.title)
                    try SQLiteBinding.text(statement, 3, notebook.coverStyle.rawValue)
                    if let folderID = notebook.folderID {
                        try SQLiteBinding.text(statement, 4, folderID.rawValue.uuidString)
                    } else {
                        try SQLiteBinding.null(statement, 4)
                    }
                    try SQLiteBinding.double(statement, 5, notebook.createdAt.timeIntervalSince1970)
                    try SQLiteBinding.double(statement, 6, notebook.updatedAt.timeIntervalSince1970)
                }
            }
        }

        // Import documents outside the library transaction so each file can fail independently.
        for url in legacyDocs {
            let data = try Data(contentsOf: url)
            let document = try DocumentCodec.decode(from: data)
            // Use recursive save path carefully — call internal insert without re-entering migrate.
            try insertDocument(document)
            let migratedURL = url.appendingPathExtension("migrated")
            try? FileManager.default.moveItem(at: url, to: migratedURL)
        }

        if libraryExists {
            let migratedLibrary = libraryJSONURL.appendingPathExtension("migrated")
            try? FileManager.default.moveItem(at: libraryJSONURL, to: migratedLibrary)
        }

        try setMeta(key: "migrated_json_v1", value: "1")
        libraryCache = nil
        documentCache.removeAll()
    }

    private func insertDocument(_ document: NotebookDocument) throws {
        try ensureNotebookRowExists(for: document)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        try database.transaction {
            try database.run(
                """
                INSERT INTO documents (
                    notebook_id, schema_major, schema_minor, title,
                    page_width, page_height, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT(notebook_id) DO UPDATE SET
                    schema_major = excluded.schema_major,
                    schema_minor = excluded.schema_minor,
                    title = excluded.title,
                    page_width = excluded.page_width,
                    page_height = excluded.page_height,
                    updated_at = excluded.updated_at;
                """
            ) { statement in
                try SQLiteBinding.text(statement, 1, document.id.rawValue.uuidString)
                try SQLiteBinding.int(statement, 2, document.schemaVersion.major)
                try SQLiteBinding.int(statement, 3, document.schemaVersion.minor)
                try SQLiteBinding.text(statement, 4, document.title)
                try SQLiteBinding.double(statement, 5, document.pageSize.width)
                try SQLiteBinding.double(statement, 6, document.pageSize.height)
                try SQLiteBinding.double(statement, 7, document.createdAt.timeIntervalSince1970)
                try SQLiteBinding.double(statement, 8, document.updatedAt.timeIntervalSince1970)
            }

            try database.run("DELETE FROM pages WHERE notebook_id = ?;") { statement in
                try SQLiteBinding.text(statement, 1, document.id.rawValue.uuidString)
            }

            for page in document.sortedPages {
                let textData = try encoder.encode(page.textObjects)
                let imageData = try encoder.encode(page.imageObjects)
                let textJSON = String(data: textData, encoding: .utf8) ?? "[]"
                let imageJSON = String(data: imageData, encoding: .utf8) ?? "[]"

                try database.run(
                    """
                    INSERT INTO pages (
                        id, notebook_id, page_index, width, height,
                        background_style, background_color,
                        drawing_format, drawing_format_version, drawing_blob,
                        text_objects_json, image_objects_json,
                        pdf_asset_id, pdf_page_index,
                        created_at, updated_at
                    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                    """
                ) { statement in
                    try SQLiteBinding.text(statement, 1, page.id.rawValue.uuidString)
                    try SQLiteBinding.text(statement, 2, document.id.rawValue.uuidString)
                    try SQLiteBinding.int(statement, 3, page.index)
                    try SQLiteBinding.double(statement, 4, page.size.width)
                    try SQLiteBinding.double(statement, 5, page.size.height)
                    try SQLiteBinding.text(statement, 6, page.background.style.rawValue)
                    try SQLiteBinding.text(statement, 7, page.background.colorHex)
                    try SQLiteBinding.text(statement, 8, page.drawing.format)
                    try SQLiteBinding.int(statement, 9, page.drawing.formatVersion)
                    try SQLiteBinding.blob(statement, 10, page.drawing.data)
                    try SQLiteBinding.text(statement, 11, textJSON)
                    try SQLiteBinding.text(statement, 12, imageJSON)
                    if let pdf = page.pdfSource {
                        try SQLiteBinding.text(statement, 13, pdf.assetID.rawValue.uuidString)
                        try SQLiteBinding.int(statement, 14, pdf.pageIndex)
                    } else {
                        try SQLiteBinding.null(statement, 13)
                        try SQLiteBinding.null(statement, 14)
                    }
                    try SQLiteBinding.double(statement, 15, page.createdAt.timeIntervalSince1970)
                    try SQLiteBinding.double(statement, 16, page.updatedAt.timeIntervalSince1970)
                }
            }
        }
    }

    private func legacyDocumentURLs() -> [URL] {
        guard FileManager.default.fileExists(atPath: legacyDocumentsDirectory.path) else { return [] }
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: legacyDocumentsDirectory,
            includingPropertiesForKeys: nil
        )) ?? []
        return urls.filter {
            $0.lastPathComponent.hasSuffix(".daydream.json")
                && !$0.lastPathComponent.contains(".migrated")
        }
    }

    private func setMeta(key: String, value: String) throws {
        try database.run(
            """
            INSERT INTO meta (key, value) VALUES (?, ?)
            ON CONFLICT(key) DO UPDATE SET value = excluded.value;
            """
        ) { statement in
            try SQLiteBinding.text(statement, 1, key)
            try SQLiteBinding.text(statement, 2, value)
        }
    }

    private func ensureDirectoryExists(_ directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
}

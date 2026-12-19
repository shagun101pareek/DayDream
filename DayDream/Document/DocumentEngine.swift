import Foundation
import Observation
import PencilKit
import UIKit

@MainActor
protocol DocumentEngineServing: AnyObject {
    var document: NotebookDocument? { get }
    var currentPageID: PageID? { get }
    var pages: [PageDocument] { get }
    var currentPage: PageDocument? { get }
    var currentPageIndex: Int? { get }
    var isLoading: Bool { get }
    var lastErrorMessage: String? { get }
    var hasUnsavedChanges: Bool { get }

    func open(notebookID: NotebookID, title: String) async
    func close() async
    func selectPage(_ pageID: PageID) async
    func addPage() async
    func deletePage(_ pageID: PageID) async
    func clearCurrentPageDrawing() async
    func updateCurrentDrawing(_ drawing: PKDrawing)
    func currentDrawing() -> PKDrawing
    func saveIfNeeded() async
    func clearError()
    func importPDF(from url: URL, filename: String) async
    func pdfBackgroundImage(for page: PageDocument) async -> UIImage?
    func exportCurrentPagePDF() async -> URL?
}

@Observable
@MainActor
final class DocumentEngine: DocumentEngineServing {
    private let persistence: PersistenceServing
    private weak var sync: SyncServing?
    private weak var collaboration: CollaborationServing?

    private(set) var document: NotebookDocument?
    private(set) var currentPageID: PageID?
    private(set) var isLoading = false
    private(set) var lastErrorMessage: String?
    private(set) var hasUnsavedChanges = false
    /// Bumps when a remote drawing should refresh the visible canvas.
    private(set) var remoteDrawingToken = UUID()

    private var saveTask: Task<Void, Never>?
    private var drawingBroadcastTask: Task<Void, Never>?
    private var pdfImageCache: [String: UIImage] = [:]
    private var isApplyingRemote = false

    init(
        persistence: PersistenceServing,
        sync: SyncServing? = nil,
        collaboration: CollaborationServing? = nil
    ) {
        self.persistence = persistence
        self.sync = sync
        self.collaboration = collaboration
    }

    var pages: [PageDocument] {
        document?.sortedPages ?? []
    }

    var currentPage: PageDocument? {
        guard let document, let currentPageID else { return nil }
        return document.pages.first { $0.id == currentPageID }
    }

    var currentPageIndex: Int? {
        guard let currentPageID else { return nil }
        return pages.firstIndex(where: { $0.id == currentPageID })
    }

    func clearError() {
        lastErrorMessage = nil
    }

    func reportError(_ message: String) {
        lastErrorMessage = message
    }

    func open(notebookID: NotebookID, title: String) async {
        saveTask?.cancel()
        isLoading = true
        lastErrorMessage = nil
        defer { isLoading = false }

        do {
            if let existing = try await persistence.loadDocument(notebookID: notebookID) {
                document = existing
            } else {
                let created = NotebookDocument.createNew(notebookID: notebookID, title: title)
                try await persistence.saveDocument(created)
                document = created
            }
            currentPageID = document?.sortedPages.first?.id
            hasUnsavedChanges = false
            pdfImageCache.removeAll()
            collaboration?.noteLocalPage(currentPageID?.rawValue)
        } catch {
            lastErrorMessage = "Couldn't open this notebook."
            document = nil
            currentPageID = nil
        }
    }

    func close() async {
        saveTask?.cancel()
        drawingBroadcastTask?.cancel()
        await saveIfNeeded()
        document = nil
        currentPageID = nil
        hasUnsavedChanges = false
        pdfImageCache.removeAll()
        collaboration?.noteLocalPage(nil)
    }

    func selectPage(_ pageID: PageID) async {
        guard document?.pages.contains(where: { $0.id == pageID }) == true else { return }
        saveTask?.cancel()
        await saveIfNeeded()
        currentPageID = pageID
        collaboration?.noteLocalPage(pageID.rawValue)
    }

    func addPage() async {
        guard var document else { return }
        let nextIndex = document.pages.count
        let page = PageDocument.blank(index: nextIndex, size: document.pageSize)
        document.pages.append(page)
        document.updatedAt = .now
        self.document = document
        currentPageID = page.id
        hasUnsavedChanges = true
        await saveIfNeeded()
        await emitOp(
            kind: .pageAdd,
            pageID: page.id,
            payload: [
                "index": .number(Double(page.index)),
                "width": .number(page.size.width),
                "height": .number(page.size.height),
            ]
        )
    }

    func deletePage(_ pageID: PageID) async {
        guard var document else { return }
        guard document.pages.count > 1 else {
            lastErrorMessage = "A notebook needs at least one page."
            return
        }
        guard document.pages.contains(where: { $0.id == pageID }) else { return }

        document.pages.removeAll { $0.id == pageID }
        document.reindexPages()
        document.updatedAt = .now
        self.document = document

        if currentPageID == pageID {
            currentPageID = document.sortedPages.first?.id
        }
        hasUnsavedChanges = true
        await saveIfNeeded()
        await emitOp(kind: .pageDelete, pageID: pageID, payload: [:])
    }

    private func emitOp(
        kind: DocumentOpKind,
        pageID: PageID?,
        payload: [String: JSONValue]
    ) async {
        guard let document, let collaboration else { return }
        let op = DocumentOp(
            documentId: document.id.rawValue.uuidString,
            kind: kind,
            pageId: pageID?.rawValue.uuidString,
            payload: payload
        )
        await collaboration.submitOp(op)
    }

    func clearCurrentPageDrawing() async {
        guard var document, let currentPageID,
              let index = document.pages.firstIndex(where: { $0.id == currentPageID }) else { return }
        document.pages[index].drawing = .emptyPencilKit
        document.pages[index].updatedAt = .now
        document.updatedAt = .now
        self.document = document
        hasUnsavedChanges = true
        await saveIfNeeded()
        await broadcastDrawing(for: currentPageID)
    }

    func updateCurrentDrawing(_ drawing: PKDrawing) {
        guard !isApplyingRemote else { return }
        guard var document, let currentPageID,
              let index = document.pages.firstIndex(where: { $0.id == currentPageID }) else { return }
        document.pages[index].drawing = DocumentCodec.makePayload(from: drawing)
        document.pages[index].updatedAt = .now
        document.updatedAt = .now
        self.document = document
        hasUnsavedChanges = true
        scheduleSave()
        scheduleDrawingBroadcast(pageID: currentPageID)
    }

    /// Apply a remote collaboration op without re-broadcasting.
    func applyRemoteOp(_ op: DocumentOp) {
        guard var document else { return }
        guard op.documentId == document.id.rawValue.uuidString else { return }

        isApplyingRemote = true
        defer { isApplyingRemote = false }

        switch op.kind {
        case DocumentOpKind.pageAdd.rawValue:
            let pageUUID = op.pageId.flatMap(UUID.init(uuidString:)) ?? UUID()
            if document.pages.contains(where: { $0.id.rawValue == pageUUID }) { return }
            let width = op.payload["width"]?.numberValue ?? document.pageSize.width
            let height = op.payload["height"]?.numberValue ?? document.pageSize.height
            let index = Int(op.payload["index"]?.numberValue ?? Double(document.pages.count))
            var page = PageDocument.blank(
                index: index,
                size: PageSize(width: width, height: height)
            )
            page.id = PageID(pageUUID)
            document.pages.append(page)
            document.reindexPages()
            document.updatedAt = .now
            self.document = document
            hasUnsavedChanges = true
            Task { await saveIfNeeded() }

        case DocumentOpKind.pageDelete.rawValue:
            guard let pageUUID = op.pageId.flatMap(UUID.init(uuidString:)) else { return }
            guard document.pages.count > 1 else { return }
            document.pages.removeAll { $0.id.rawValue == pageUUID }
            document.reindexPages()
            document.updatedAt = .now
            if currentPageID?.rawValue == pageUUID {
                currentPageID = document.sortedPages.first?.id
                collaboration?.noteLocalPage(currentPageID?.rawValue)
            }
            self.document = document
            hasUnsavedChanges = true
            Task { await saveIfNeeded() }

        case DocumentOpKind.drawingReplace.rawValue:
            guard let pageUUID = op.pageId.flatMap(UUID.init(uuidString:)),
                  let index = document.pages.firstIndex(where: { $0.id.rawValue == pageUUID })
            else { return }
            let format = op.payload["format"]?.stringValue ?? DrawingPayload.pencilKitFormat
            let formatVersion = Int(op.payload["formatVersion"]?.numberValue ?? 1)
            let base64 = op.payload["dataBase64"]?.stringValue ?? ""
            let data = Data(base64Encoded: base64) ?? Data()
            document.pages[index].drawing = DrawingPayload(
                format: format,
                formatVersion: formatVersion,
                data: data
            )
            document.pages[index].updatedAt = .now
            document.updatedAt = .now
            self.document = document
            hasUnsavedChanges = true
            if currentPageID?.rawValue == pageUUID {
                remoteDrawingToken = UUID()
            }
            Task { await saveIfNeeded() }

        default:
            break
        }
    }

    func currentDrawing() -> PKDrawing {
        guard let page = currentPage else { return PKDrawing() }
        return (try? DocumentCodec.makeDrawing(from: page.drawing)) ?? PKDrawing()
    }

    func saveIfNeeded() async {
        guard hasUnsavedChanges, var document else { return }
        document.updatedAt = .now
        do {
            try await persistence.saveDocument(document)
            self.document = document
            hasUnsavedChanges = false
            lastErrorMessage = nil
            ThumbnailCache.shared.invalidate(notebookID: document.id.rawValue)
            // Queue cloud backup without blocking the canvas.
            sync?.enqueuePendingChange(documentID: document.id.rawValue)
        } catch {
            lastErrorMessage = "Couldn't save this notebook."
        }
    }

    func importPDF(from url: URL, filename: String) async {
        guard var document else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            await saveIfNeeded()
            let asset = try await persistence.storePDF(
                notebookID: document.id,
                sourceURL: url,
                filename: filename
            )
            guard let pdfURL = try await persistence.pdfFileURL(for: asset.id) else {
                throw PDFSupportError.unreadable
            }

            let importCount = min(asset.pageCount, PDFSupport.maxImportPages)
            var nextIndex = document.pages.count
            var firstNewPageID: PageID?

            // If the notebook still has a single empty blank page, replace it.
            if document.pages.count == 1,
               let only = document.pages.first,
               only.drawing.isEmpty,
               only.pdfSource == nil {
                document.pages.removeAll()
                nextIndex = 0
            }

            for pageIndex in 0..<importCount {
                let size = try PDFSupport.pageSize(at: pdfURL, pageIndex: pageIndex)
                let page = PageDocument.pdfPage(
                    index: nextIndex,
                    size: size,
                    source: PDFPageSource(assetID: asset.id, pageIndex: pageIndex)
                )
                if firstNewPageID == nil { firstNewPageID = page.id }
                document.pages.append(page)
                nextIndex += 1
            }

            document.schemaVersion = .current
            document.updatedAt = .now
            document.reindexPages()
            self.document = document
            currentPageID = firstNewPageID ?? document.sortedPages.first?.id
            hasUnsavedChanges = true
            await saveIfNeeded()

            if asset.pageCount > PDFSupport.maxImportPages {
                lastErrorMessage = "Imported the first \(PDFSupport.maxImportPages) pages of this PDF."
            }
        } catch {
            lastErrorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't import this PDF."
        }
    }

    func pdfBackgroundImage(for page: PageDocument) async -> UIImage? {
        guard let source = page.pdfSource else { return nil }
        let cacheKey = "\(source.assetID.rawValue.uuidString)-\(source.pageIndex)-\(Int(page.size.width))x\(Int(page.size.height))"
        if let cached = pdfImageCache[cacheKey] {
            return cached
        }

        do {
            guard let url = try await persistence.pdfFileURL(for: source.assetID) else { return nil }
            let image = try PDFSupport.renderPageImage(
                at: url,
                pageIndex: source.pageIndex,
                size: page.size.cgSize
            )
            pdfImageCache[cacheKey] = image
            return image
        } catch {
            return nil
        }
    }

    func exportCurrentPagePDF() async -> URL? {
        guard let page = currentPage else { return nil }
        await saveIfNeeded()

        do {
            let drawing = try DocumentCodec.makeDrawing(from: page.drawing)
            var pdfURL: URL?
            if let source = page.pdfSource {
                pdfURL = try await persistence.pdfFileURL(for: source.assetID)
            }

            let filename = "DayDream-Page-\(page.index + 1).pdf"
            let destination = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }

            try PDFSupport.exportAnnotatedPage(
                pdfURL: pdfURL,
                pdfPageIndex: page.pdfSource?.pageIndex,
                pageSize: page.size.cgSize,
                drawing: drawing,
                destinationURL: destination
            )
            return destination
        } catch {
            lastErrorMessage = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't export this page."
            return nil
        }
    }

    private func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            await self?.saveIfNeeded()
        }
    }

    private func scheduleDrawingBroadcast(pageID: PageID) {
        drawingBroadcastTask?.cancel()
        drawingBroadcastTask = Task { [weak self] in
            // Debounce so strokes stay smooth; network never blocks ink.
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            await self?.broadcastDrawing(for: pageID)
        }
    }

    private func broadcastDrawing(for pageID: PageID) async {
        guard !isApplyingRemote, let document else { return }
        guard let page = document.pages.first(where: { $0.id == pageID }) else { return }
        await emitOp(
            kind: .drawingReplace,
            pageID: pageID,
            payload: [
                "format": .string(page.drawing.format),
                "formatVersion": .number(Double(page.drawing.formatVersion)),
                "dataBase64": .string(page.drawing.data.base64EncodedString()),
            ]
        )
    }
}

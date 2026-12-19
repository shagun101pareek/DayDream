import CoreGraphics
import Foundation

// MARK: - Identifiers

struct NotebookID: Hashable, Codable, Sendable {
    let rawValue: UUID

    init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}

struct FolderID: Hashable, Codable, Sendable {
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

struct DocumentVersion: Hashable, Codable, Sendable, Comparable {
    var major: Int
    var minor: Int

    static let current = DocumentVersion(major: 1, minor: 1)

    static func < (lhs: DocumentVersion, rhs: DocumentVersion) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        return lhs.minor < rhs.minor
    }

    var displayString: String { "\(major).\(minor)" }
}

// MARK: - Library metadata

enum NotebookCoverStyle: String, CaseIterable, Codable, Sendable, Identifiable {
    case lilac
    case blush
    case mist
    case plum
    case sky
    case cream

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lilac: "Lilac"
        case .blush: "Blush"
        case .mist: "Mist"
        case .plum: "Plum"
        case .sky: "Sky"
        case .cream: "Cream"
        }
    }
}

struct FolderSummary: Identifiable, Hashable, Codable, Sendable {
    var id: FolderID
    var name: String
    var createdAt: Date
    var updatedAt: Date

    var identity: UUID { id.rawValue }
}

struct NotebookSummary: Identifiable, Hashable, Codable, Sendable {
    var id: NotebookID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var coverStyle: NotebookCoverStyle
    var folderID: FolderID?

    var identity: UUID { id.rawValue }

    init(
        id: NotebookID = NotebookID(),
        title: String,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        coverStyle: NotebookCoverStyle = .lilac,
        folderID: FolderID? = nil
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.coverStyle = coverStyle
        self.folderID = folderID
    }
}

struct LibrarySnapshot: Codable, Sendable {
    var notebooks: [NotebookSummary]
    var folders: [FolderSummary]

    static let empty = LibrarySnapshot(notebooks: [], folders: [])
}

// MARK: - Document model (platform-independent)

enum PageBackgroundStyle: String, Codable, Sendable, CaseIterable {
    case blank
    case lined
    case dotted
    case pdf
}

struct PageBackground: Hashable, Codable, Sendable {
    var style: PageBackgroundStyle
    var colorHex: String

    static let cozyBlank = PageBackground(style: .blank, colorHex: "#FCFBFF")
    static let pdfPaper = PageBackground(style: .pdf, colorHex: "#FFFFFF")
}

struct PDFAssetID: Hashable, Codable, Sendable {
    let rawValue: UUID

    init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}

/// Links a notebook page to a stored PDF file page.
struct PDFPageSource: Hashable, Codable, Sendable {
    var assetID: PDFAssetID
    /// Zero-based page index inside the PDF.
    var pageIndex: Int
}

struct PDFAssetRecord: Hashable, Codable, Sendable, Identifiable {
    var id: PDFAssetID
    var notebookID: NotebookID
    var originalFilename: String
    var relativePath: String
    var pageCount: Int
    var createdAt: Date

    var identity: UUID { id.rawValue }
}

/// Drawing bytes are opaque to the backend; `format` drives migration.
struct DrawingPayload: Hashable, Codable, Sendable {
    /// e.g. `apple.pencilkit`
    var format: String
    var formatVersion: Int
    var data: Data

    static let pencilKitFormat = "apple.pencilkit"
    static let pencilKitFormatVersion = 1

    static var emptyPencilKit: DrawingPayload {
        DrawingPayload(format: pencilKitFormat, formatVersion: pencilKitFormatVersion, data: Data())
    }

    var isEmpty: Bool { data.isEmpty }
}

struct TextObject: Hashable, Codable, Sendable, Identifiable {
    var id: UUID
    var text: String
    var x: Double
    var y: Double
    var width: Double
    var height: Double
}

struct ImageObject: Hashable, Codable, Sendable, Identifiable {
    var id: UUID
    var assetName: String
    var x: Double
    var y: Double
    var width: Double
    var height: Double
}

struct PageSize: Hashable, Codable, Sendable {
    var width: Double
    var height: Double

    static let defaultPortrait = PageSize(width: 834, height: 1112)

    var cgSize: CGSize { CGSize(width: width, height: height) }
}

struct PageDocument: Identifiable, Hashable, Codable, Sendable {
    var id: PageID
    var index: Int
    var size: PageSize
    var background: PageBackground
    var drawing: DrawingPayload
    var textObjects: [TextObject]
    var imageObjects: [ImageObject]
    var pdfSource: PDFPageSource?
    var createdAt: Date
    var updatedAt: Date

    var identity: UUID { id.rawValue }
    var isPDFPage: Bool { pdfSource != nil }

    static func blank(index: Int, size: PageSize = .defaultPortrait) -> PageDocument {
        let now = Date.now
        return PageDocument(
            id: PageID(),
            index: index,
            size: size,
            background: .cozyBlank,
            drawing: .emptyPencilKit,
            textObjects: [],
            imageObjects: [],
            pdfSource: nil,
            createdAt: now,
            updatedAt: now
        )
    }

    static func pdfPage(
        index: Int,
        size: PageSize,
        source: PDFPageSource
    ) -> PageDocument {
        let now = Date.now
        return PageDocument(
            id: PageID(),
            index: index,
            size: size,
            background: .pdfPaper,
            drawing: .emptyPencilKit,
            textObjects: [],
            imageObjects: [],
            pdfSource: source,
            createdAt: now,
            updatedAt: now
        )
    }
}

struct NotebookDocument: Identifiable, Hashable, Codable, Sendable {
    var id: NotebookID
    var schemaVersion: DocumentVersion
    var title: String
    var pageSize: PageSize
    var pages: [PageDocument]
    var createdAt: Date
    var updatedAt: Date

    var identity: UUID { id.rawValue }

    var sortedPages: [PageDocument] {
        pages.sorted { $0.index < $1.index }
    }

    static func createNew(notebookID: NotebookID, title: String) -> NotebookDocument {
        let now = Date.now
        let firstPage = PageDocument.blank(index: 0)
        return NotebookDocument(
            id: notebookID,
            schemaVersion: .current,
            title: title,
            pageSize: .defaultPortrait,
            pages: [firstPage],
            createdAt: now,
            updatedAt: now
        )
    }

    mutating func reindexPages() {
        let ordered = sortedPages
        pages = ordered.enumerated().map { offset, page in
            var copy = page
            copy.index = offset
            return copy
        }
    }
}

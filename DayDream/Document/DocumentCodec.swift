import Foundation
import PencilKit

enum DocumentCodecError: Error, LocalizedError {
    case unsupportedSchema(DocumentVersion)
    case unsupportedDrawingFormat(String)
    case corruptDrawingData

    var errorDescription: String? {
        switch self {
        case .unsupportedSchema(let version):
            "Unsupported document schema \(version.displayString)."
        case .unsupportedDrawingFormat(let format):
            "Unsupported drawing format “\(format)”."
        case .corruptDrawingData:
            "Drawing data could not be decoded."
        }
    }
}

/// Serialize / deserialize platform-independent notebook documents.
enum DocumentCodec {
    static func encode(_ document: NotebookDocument) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(document)
    }

    static func decode(from data: Data) throws -> NotebookDocument {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var document = try decoder.decode(NotebookDocument.self, from: data)
        try migrateIfNeeded(&document)
        document.reindexPages()
        return document
    }

    static func migrateIfNeeded(_ document: inout NotebookDocument) throws {
        if document.schemaVersion > DocumentVersion.current {
            throw DocumentCodecError.unsupportedSchema(document.schemaVersion)
        }

        // Future migrations land here (e.g. 1.0 → 1.1).
        if document.schemaVersion < DocumentVersion.current {
            document.schemaVersion = .current
            document.updatedAt = .now
        }

        for index in document.pages.indices {
            try validateDrawingPayload(&document.pages[index].drawing)
        }
    }

    static func validateDrawingPayload(_ payload: inout DrawingPayload) throws {
        guard payload.format == DrawingPayload.pencilKitFormat else {
            throw DocumentCodecError.unsupportedDrawingFormat(payload.format)
        }

        if payload.formatVersion > DrawingPayload.pencilKitFormatVersion {
            throw DocumentCodecError.unsupportedDrawingFormat(
                "\(payload.format) v\(payload.formatVersion)"
            )
        }

        payload.formatVersion = DrawingPayload.pencilKitFormatVersion
    }

    static func makePayload(from drawing: PKDrawing) -> DrawingPayload {
        DrawingPayload(
            format: DrawingPayload.pencilKitFormat,
            formatVersion: DrawingPayload.pencilKitFormatVersion,
            data: drawing.dataRepresentation()
        )
    }

    static func makeDrawing(from payload: DrawingPayload) throws -> PKDrawing {
        var copy = payload
        try validateDrawingPayload(&copy)
        if copy.data.isEmpty {
            return PKDrawing()
        }
        do {
            return try PKDrawing(data: copy.data)
        } catch {
            throw DocumentCodecError.corruptDrawingData
        }
    }
}

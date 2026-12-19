import PencilKit
import XCTest
@testable import DayDream

final class DocumentCodecTests: XCTestCase {
    func testRoundTripEmptyNotebook() throws {
        let notebookID = NotebookID()
        let original = NotebookDocument.createNew(notebookID: notebookID, title: "Morning Pages")
        let data = try DocumentCodec.encode(original)
        let decoded = try DocumentCodec.decode(from: data)

        XCTAssertEqual(decoded.id, original.id)
        XCTAssertEqual(decoded.title, "Morning Pages")
        XCTAssertEqual(decoded.pages.count, 1)
        XCTAssertEqual(decoded.schemaVersion, DocumentVersion.current)
        XCTAssertTrue(decoded.pages[0].drawing.isEmpty)
    }

    func testRoundTripWithDrawingPayload() throws {
        var document = NotebookDocument.createNew(notebookID: NotebookID(), title: "Ink")
        let originalPayload = DocumentCodec.makePayload(from: PKDrawing())
        document.pages[0].drawing = originalPayload

        let decoded = try DocumentCodec.decode(from: DocumentCodec.encode(document))
        XCTAssertEqual(decoded.pages[0].drawing.format, DrawingPayload.pencilKitFormat)
        XCTAssertEqual(decoded.pages[0].drawing.data, originalPayload.data)

        let restored = try DocumentCodec.makeDrawing(from: decoded.pages[0].drawing)
        XCTAssertTrue(restored.strokes.isEmpty)
    }

    func testRejectsUnsupportedDrawingFormat() {
        var payload = DrawingPayload(format: "foreign.format", formatVersion: 1, data: Data())
        XCTAssertThrowsError(try DocumentCodec.validateDrawingPayload(&payload)) { error in
            guard case DocumentCodecError.unsupportedDrawingFormat = error else {
                return XCTFail("Expected unsupportedDrawingFormat")
            }
        }
    }

    func testMigratesOlderSchemaVersion() throws {
        var document = NotebookDocument.createNew(notebookID: NotebookID(), title: "Legacy")
        document.schemaVersion = DocumentVersion(major: 1, minor: 0)
        try DocumentCodec.migrateIfNeeded(&document)
        XCTAssertEqual(document.schemaVersion, .current)
    }

    func testReindexPagesAfterDecode() throws {
        var document = NotebookDocument.createNew(notebookID: NotebookID(), title: "Pages")
        document.pages.append(PageDocument.blank(index: 99))
        document.pages.append(PageDocument.blank(index: 5))
        let decoded = try DocumentCodec.decode(from: DocumentCodec.encode(document))
        XCTAssertEqual(decoded.pages.map(\.index), [0, 1, 2])
    }
}

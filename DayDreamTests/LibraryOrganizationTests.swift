import XCTest
@testable import DayDream

final class LibraryOrganizationTests: XCTestCase {
    func testLibrarySortLabelsAreUnique() {
        let labels = Set(LibrarySort.allCases.map(\.label))
        XCTAssertEqual(labels.count, LibrarySort.allCases.count)
    }

    func testDocumentOpKindsAreWireStable() {
        XCTAssertEqual(DocumentOpKind.drawingReplace.rawValue, "drawing.replace")
        XCTAssertEqual(DocumentOpKind.pageAdd.rawValue, "page.add")
        XCTAssertEqual(DocumentOpKind.presencePing.rawValue, "presence.ping")
    }

    func testJSONValueRoundTrip() throws {
        let value: [String: JSONValue] = [
            "format": .string("apple.pencilkit"),
            "formatVersion": .number(1),
            "empty": .bool(false),
            "nested": .object(["ok": .null]),
        ]
        let data = try JSONEncoder().encode(value)
        let decoded = try JSONDecoder().decode([String: JSONValue].self, from: data)
        XCTAssertEqual(decoded["format"]?.stringValue, "apple.pencilkit")
        XCTAssertEqual(decoded["formatVersion"]?.numberValue, 1)
    }

    func testPendingOpTypeWireValue() {
        XCTAssertEqual(PendingOpType.uploadDocument.rawValue, "upload_document")
    }

    func testNotebookPageStatsHashable() {
        let a = NotebookPageStats(pageCount: 3, hasInk: true, hasPDF: false)
        let b = NotebookPageStats(pageCount: 3, hasInk: true, hasPDF: false)
        XCTAssertEqual(a, b)
    }
}

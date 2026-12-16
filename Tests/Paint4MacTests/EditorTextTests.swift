import XCTest
import PaintCore
@testable import Paint4Mac

final class EditorTextTests: XCTestCase {
    func testTextClickCapturesOriginAndReversesInkAndPaperForSecondaryButton() {
        let e = Editor()
        e.choose(.text)
        e.foreground = 0xff12abcd
        e.background = 0xff8a2303
        e.click(7, 4, right: true)
        XCTAssertEqual(e.dialog, .text)
        XCTAssertEqual(e.textOrigin, PixelPoint(7, 4))
        XCTAssertEqual(e.textInk, e.background)
        XCTAssertEqual(e.textPaper, e.foreground)
        e.dialog = nil
        XCTAssertFalse(e.dirty)
        XCTAssertTrue(e.past.isEmpty)
    }

    func testMultilineTextDrawsBelowAnchorInOneUndoStep() {
        let e = Editor()
        let blank = Bitmap(width: 150, height: 96)
        e.reset(blank)
        e.choose(.text)
        e.click(12, 8)
        e.dialog = nil
        e.addText("HI\nHI", family: "Helvetica", size: 20, bold: true, italic: false)
        let painted = e.image
        let rows = Set(painted.pixels.indices.filter { painted.pixels[$0] != 0xffffffff }.map { $0 / painted.width })
        // Avoid dependencies on exact anti-aliasing or glyph widths.
        XCTAssertTrue(rows.contains { (8..<30).contains($0) })
        XCTAssertTrue(rows.contains { (32..<60).contains($0) })
        XCTAssertFalse(rows.contains { $0 < 8 || $0 > 70 })
        XCTAssertEqual(e.past.count, 1)
        e.undo()
        XCTAssertTrue(e.image == blank)
        e.redo()
        XCTAssertTrue(e.image == painted)
    }

    func testOpaquePaperAddsBackgroundAndClipsAtImageEdge() {
        let e = Editor()
        let paper: UInt32 = 0xffff0000
        let blank = Bitmap(width: 48, height: 32, color: 0xff0000ff)
        for opaque in [false, true] {
            e.reset(blank)
            e.opaque = opaque
            e.background = paper
            e.choose(.text)
            e.click(28, 15)
            e.dialog = nil
            e.addText("HI\nHI", family: "Helvetica", size: 14, bold: false, italic: true)
            XCTAssertTrue(e.dirty)
            XCTAssertEqual(e.image.pixels.contains(paper), opaque)
            XCTAssertEqual(e.image[0, 0], blank[0, 0])
            XCTAssertEqual(e.image[47, 14], blank[47, 14])
            e.undo()
            XCTAssertFalse(e.dirty)
        }
    }
}

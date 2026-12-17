import XCTest
import PaintCore
@testable import Paint4Mac

final class EditorTextTests: XCTestCase {
    func testTextClickKeepsInkAndPaperForSecondaryButton() {
        let e = Editor()
        e.choose(.text)
        e.foreground = 0xff12abcd
        e.background = 0xff8a2303
        e.click(7, 4, right: true)
        XCTAssertNotNil(e.textDraft)
        XCTAssertEqual(e.textOrigin, PixelPoint(7, 4))
        XCTAssertEqual(e.foreground, 0xff12abcd)
        XCTAssertEqual(e.background, 0xff8a2303)
        e.cancel()
        XCTAssertFalse(e.dirty)
        XCTAssertTrue(e.past.isEmpty)
    }

    func testMultilineTextDrawsBelowAnchorInOneUndoStep() {
        let e = Editor()
        let blank = Bitmap(width: 150, height: 96)
        e.reset(blank)
        e.choose(.text)
        e.stroke(from: .init(12, 8), to: .init(149, 95))
        e.textDraft?.family = "Helvetica"
        e.textDraft?.size = "20"
        e.textDraft?.bold = true
        e.textDraft?.text = "HI\nHI"
        XCTAssertTrue(e.commitText())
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
            e.textDraft?.family = "Helvetica"
            e.textDraft?.size = "14"
            e.textDraft?.italic = true
            e.textDraft?.text = "HI\nHI"
            XCTAssertTrue(e.commitText())
            XCTAssertTrue(e.dirty)
            XCTAssertEqual(e.image.pixels.contains(paper), opaque)
            XCTAssertEqual(e.image[0, 0], blank[0, 0])
            XCTAssertEqual(e.image[47, 14], blank[47, 14])
            e.undo()
            XCTAssertFalse(e.dirty)
        }
    }

    func testOptionClickHasAnIndependentPixelSizeSheet() {
        let e = Editor()
        e.choose(.text)
        e.stroke(from: .init(7, 4), to: .init(40, 30))
        e.textDraft?.text = "Discard this"
        e.cancel()
        e.stroke(from: .init(48, 10), to: .init(48, 10), option: true)
        XCTAssertEqual(e.dialog, .text)
        XCTAssertEqual(e.textOrigin, .init(48, 10))
        XCTAssertNil(e.textDraft)
        XCTAssertNil(e.textBox)
        XCTAssertFalse(e.canPresent)
        XCTAssertFalse(e.dirty)
    }
}

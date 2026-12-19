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

    func testArialLinePositionsAndSolidInkSurviveWrappingAtEightAndSixteenPoints() {
        func ink(size: Int, width: Int, height: Int, starts: [Int]) -> Int {
            let e = Editor()
            e.reset(Bitmap(width: 240, height: 150))
            e.choose(.text)
            e.stroke(from: .init(10, 10), to: .init(10 + width, 10 + height))
            e.textDraft?.family = "Arial"
            e.textDraft?.size = String(size)
            e.textDraft?.text = "Meet at the pier\nFriday at sunset"
            let sample = "Arial \(size) px in \(width) × \(height)"
            // Four 14-pixel lines need three full increments beyond the 25-pixel box.
            XCTAssertEqual(e.textInterior?.height, CGFloat(height == 25 ? 67 : height), sample)
            XCTAssertTrue(e.commitText(), sample)
            let image = e.image
            XCTAssertEqual(Set(image.pixels), [e.foreground, e.background], sample)
            let pixels = image.pixels.indices.filter { image.pixels[$0] == e.foreground }
            let rows = Set(pixels.map { $0 / image.width })
            let firstRows = rows.filter { !rows.contains($0 - 1) }.sorted()
            XCTAssertEqual(firstRows.count, starts.count, sample)
            // Mac glyphs can differ by one row at the top of a line.
            for (actual, expected) in zip(firstRows, starts) {
                XCTAssertLessThanOrEqual(abs(actual - expected), 1, sample)
            }
            return pixels.count
        }

        // The text toolbar converts points to canvas pixels at 96 dpi.
        let small = ink(size: 11, width: 210, height: 90, starts: [13, 27])
        XCTAssertEqual(ink(size: 11, width: 50, height: 25, starts: [13, 27, 41, 55]), small)
        let large = ink(size: 21, width: 210, height: 90, starts: [14, 38])
        XCTAssertEqual(ink(size: 21, width: 100, height: 120, starts: [14, 38, 62, 86]), large)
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

    func testResizedTextCommitsOnlyInsideTheNewBoxInOneUndoStep() {
        let e = Editor()
        let blank = Bitmap(width: 130, height: 84, color: 0xff0000ff)
        e.reset(blank)
        e.choose(.text)
        e.opaque = true
        e.background = 0xffff0000
        e.stroke(from: .init(12, 8), to: .init(118, 67))
        e.textDraft?.text = "Hi"
        // Grab off center and release beyond the last drag event.
        e.beginTextDrag(at: .init(11, 7), action: .resize(horizontal: -1, vertical: -1))
        e.drag(.init(19, 10), shift: false)
        e.up(.init(23, 17), shift: false)
        XCTAssertEqual(e.textOrigin, .init(24, 18))
        XCTAssertEqual(e.textInterior, CGRect(x: 24, y: 18, width: 94, height: 49))
        XCTAssertEqual(e.textDraft?.text, "Hi")
        XCTAssertEqual(e.image, blank)
        XCTAssertTrue(e.past.isEmpty)
        XCTAssertTrue(e.commitText())
        XCTAssertEqual(e.image[24, 18], e.background)
        XCTAssertEqual(e.image[117, 66], e.background)
        for (x, y) in [(23, 18), (24, 17), (118, 66), (117, 67)] {
            XCTAssertEqual(e.image[x, y], blank[x, y])
        }
        XCTAssertTrue(e.image.pixels.contains(e.foreground))
        XCTAssertEqual(e.past, [blank])
        e.undo()
        XCTAssertEqual(e.image, blank)
    }

    func testNarrowingReflowsTextAndCancelRestoresTheEditableBox() {
        let e = Editor()
        e.choose(.text)
        e.stroke(from: .init(10, 10), to: .init(250, 40))
        e.textDraft?.text = "one two three four five"
        let original = e.textInterior
        e.beginTextDrag(at: .init(10, 25), action: .resize(horizontal: -1, vertical: 0))
        e.drag(.init(320, 80), shift: false)
        XCTAssertEqual(e.textOrigin, .init(225, 10))
        XCTAssertEqual(e.textInterior?.width, 25)
        XCTAssertGreaterThan(e.textInterior?.height ?? 0, 30)
        e.cancel()
        e.up(.init(320, 80), shift: false)
        XCTAssertEqual(e.textInterior, original)
        XCTAssertEqual(e.textOrigin, .init(10, 10))
        XCTAssertEqual(e.textDraft?.text, "one two three four five")
        XCTAssertFalse(e.hasActiveGesture)
        e.cancel()
        XCTAssertNil(e.textDraft)
        XCTAssertTrue(e.past.isEmpty)
        XCTAssertFalse(e.dirty)
    }

    func testTextResizeFitsTheMinimumBoxInsideATinyCanvas() {
        let e = Editor()
        e.reset(Bitmap(width: 14, height: 9))
        e.choose(.text)
        e.click(11, 7)
        e.beginTextDrag(at: .init(11, 7), action: .resize(horizontal: -1, vertical: -1))
        e.up(.init(-20, -20), shift: false)
        let canvas = CGRect(x: 0, y: 0, width: 14, height: 9)
        XCTAssertEqual(e.textInterior, canvas)
        e.beginTextDrag(at: .init(14, 9), action: .resize(horizontal: 1, vertical: 1))
        e.up(.init(-20, -20), shift: false)
        XCTAssertEqual(e.textInterior, canvas)
        XCTAssertNotNil(e.textDraft)
        XCTAssertFalse(e.dirty)
    }

    func testTextMoveKeepsTheGrabOffsetAndSizeAtEveryCanvasEdge() {
        let e = Editor()
        e.reset(Bitmap(width: 150, height: 90))
        e.choose(.text)
        e.stroke(from: .init(15, 9), to: .init(71, 41))
        e.textDraft?.text = "Hi"
        e.beginTextDrag(at: .init(36, 9), action: .move)
        e.drag(.init(-100, -100), shift: false)
        XCTAssertEqual(e.textInterior, CGRect(x: 0, y: 0, width: 56, height: 32))
        e.drag(.init(300, 300), shift: false)
        XCTAssertEqual(e.textInterior, CGRect(x: 94, y: 58, width: 56, height: 32))
        e.drag(.init(40, 14), shift: false)
        XCTAssertEqual(e.textOrigin, .init(19, 14))
        e.up(.init(46, 16), shift: false)
        XCTAssertEqual(e.textInterior, CGRect(x: 25, y: 16, width: 56, height: 32))
        XCTAssertEqual(e.textDraft?.text, "Hi")
        XCTAssertFalse(e.hasActiveGesture)
        XCTAssertFalse(e.dirty)
    }

    func testCanceledMoveKeepsTheLastPositionForTypingAndReflow() {
        let e = Editor()
        e.choose(.text)
        e.stroke(from: .init(10, 10), to: .init(250, 40))
        e.textDraft?.text = "one"
        e.beginTextDrag(at: .init(50, 10), action: .move)
        e.up(.init(80, 60), shift: false)
        e.beginTextDrag(at: .init(80, 60), action: .move)
        e.drag(.init(16, 5), shift: false)
        e.cancel()
        e.up(.init(16, 5), shift: false)
        XCTAssertEqual(e.textInterior, CGRect(x: 40, y: 60, width: 240, height: 30))
        e.textDraft?.text += " two three four five"
        e.beginTextDrag(at: .init(280, 75), action: .resize(horizontal: 1, vertical: 0))
        e.up(.init(65, 75), shift: false)
        XCTAssertEqual(e.textDraft?.text, "one two three four five")
        XCTAssertEqual(e.textOrigin, .init(40, 60))
        XCTAssertEqual(e.textInterior?.width, 25)
        XCTAssertGreaterThan(e.textInterior?.height ?? 0, 30)
        XCTAssertTrue(e.past.isEmpty)
    }

    func testMovingTextAwayFromTheBottomRevealsClippedLines() {
        let e = Editor()
        e.reset(Bitmap(width: 120, height: 100))
        e.choose(.text)
        e.stroke(from: .init(10, 90), to: .init(90, 100))
        e.textDraft?.text = "first\nsecond"
        XCTAssertEqual(e.textInterior?.height, 10)
        e.beginTextDrag(at: .init(35, 90), action: .move)
        e.up(.init(35, 10), shift: false)
        XCTAssertEqual(e.textInterior?.width, 80)
        XCTAssertGreaterThan(e.textInterior?.height ?? 0, 20)
        XCTAssertTrue(e.commitText())
        let ink = e.image.pixels.indices.filter { e.image.pixels[$0] == e.foreground }
        XCTAssertTrue(ink.contains { $0 / 120 > 24 })
        XCTAssertFalse(ink.contains { $0 / 120 >= 90 })
    }

    func testMovedTextRendersOnlyAtTheDestinationAsOneEdit() {
        let blank = Bitmap(width: 150, height: 90, color: 0xff0000ff)
        for opaque in [false, true] {
            let e = Editor()
            e.reset(blank)
            e.choose(.text)
            e.opaque = opaque
            e.background = 0xffff0000
            e.stroke(from: .init(5, 6), to: .init(65, 36))
            e.textDraft?.text = "Hi"
            e.beginTextDrag(at: .init(5, 14), action: .move)
            e.up(.init(80, 58), shift: false)
            XCTAssertEqual(e.image, blank)
            XCTAssertTrue(e.commitText())
            let ink = e.image.pixels.indices.filter { e.image.pixels[$0] == e.foreground }
            XCTAssertFalse(ink.isEmpty)
            XCTAssertTrue(ink.allSatisfy { (80..<140).contains($0 % 150) && (50..<80).contains($0 / 150) })
            XCTAssertEqual(e.image[139, 79], opaque ? e.background : blank[139, 79])
            XCTAssertEqual(e.image[5, 6], blank[5, 6])
            XCTAssertEqual(e.past, [blank])
            e.undo()
            XCTAssertEqual(e.image, blank)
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

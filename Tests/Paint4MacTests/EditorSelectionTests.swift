import XCTest
import PaintCore
@testable import Paint4Mac

final class EditorSelectionTests: XCTestCase {
    private let white: UInt32 = 0xffffffff, red: UInt32 = 0xffff0000
    private let blue: UInt32 = 0xff0000ff, green: UInt32 = 0xff00ff00

    /// A two-by-one motif and a distant landmark expose misplaced or overbroad edits.
    private func sample() -> Editor {
        let e = Editor()
        var source = Bitmap(width: 12, height: 8)
        source[1, 1] = red
        source[2, 1] = blue
        source[11, 7] = green
        e.reset(source)
        e.choose(.select)
        return e
    }

    func testReverseDragIncludesEndpointsAndMoveUsesPointerOffset() throws {
        let e = sample()
        let original = e.image
        e.down(.init(2, 1), right: false, option: false, clicks: 1)
        e.drag(.init(1, 1), shift: false)
        XCTAssertEqual(e.marquee, CGRect(x: 1, y: 1, width: 2, height: 1))
        e.up(.init(1, 1), shift: false)
        XCTAssertNil(e.marquee)
        let selected = try XCTUnwrap(e.selection)
        XCTAssertEqual(selected.content.pixels, [red, blue])
        XCTAssertEqual(e.image, original)
        XCTAssertTrue(e.past.isEmpty)

        e.stroke(from: .init(2, 1), to: .init(5, 3))
        XCTAssertEqual(e.selection?.origin, PixelPoint(4, 3))
        XCTAssertEqual(e.image[1, 1], white)
        XCTAssertEqual(e.image[2, 1], white)
        XCTAssertEqual(e.image[4, 3], red)
        XCTAssertEqual(e.image[5, 3], blue)
        XCTAssertEqual(e.image[11, 7], green)
        XCTAssertEqual(e.past, [original])
        e.undo()
        XCTAssertNil(e.selection)
        XCTAssertEqual(e.image, original)
        e.redo()
        XCTAssertEqual(e.image[5, 3], blue)
    }

    func testOptionDragCopiesAndClearingTheCopyRestoresDestination() {
        let e = sample()
        let original = e.image
        e.stroke(from: .init(1, 1), to: .init(2, 1))
        e.stroke(from: .init(1, 1), to: .init(10, 7), option: true)
        XCTAssertEqual(e.image[1, 1], red)
        XCTAssertEqual(e.image[2, 1], blue)
        XCTAssertEqual(e.image[10, 7], red)
        XCTAssertEqual(e.image[11, 7], blue)
        e.clear()
        XCTAssertNil(e.selection)
        XCTAssertEqual(e.image, original)
        XCTAssertFalse(e.dirty)
        e.undo()
        XCTAssertEqual(e.image[11, 7], blue)
    }

    func testCancelDuringDragRestoresImageWithoutHistoryEntry() {
        let e = sample()
        let original = e.image
        e.stroke(from: .init(1, 1), to: .init(2, 1))
        e.down(.init(2, 1), right: false, option: false, clicks: 1)
        e.drag(.init(0, 0), shift: false)
        XCTAssertEqual(e.image[0, 0], blue)
        e.cancel()
        XCTAssertNil(e.selection)
        XCTAssertEqual(e.image, original)
        XCTAssertTrue(e.past.isEmpty)
    }

    func testLassoClearLeavesPixelsOutsideTriangularMask() throws {
        let e = Editor()
        let original = Bitmap(width: 9, height: 9, color: red)
        e.reset(original)
        e.background = blue
        e.choose(.lasso)
        e.down(.init(1, 1), right: false, option: false, clicks: 1)
        e.drag(.init(7, 1), shift: false)
        e.drag(.init(1, 7), shift: false)
        e.up(.init(1, 1), shift: false)
        let mask = try XCTUnwrap(e.selection).content
        XCTAssertEqual(mask[1, 1], red)
        XCTAssertEqual(mask[5, 5], 0)
        e.clear()
        XCTAssertEqual(e.image[2, 2], blue)
        XCTAssertEqual(e.image[6, 6], red)
        XCTAssertEqual(e.image[0, 0], red)
        e.undo()
        XCTAssertEqual(e.image, original)
    }

    func testSelectionRotationDoesNotRotateCanvasAndSwitchingToolsCommits() {
        let e = sample()
        e.stroke(from: .init(1, 1), to: .init(2, 1))
        e.transform { $0.rotated(quarterTurns: 1) }
        XCTAssertEqual(e.selection?.bounds, CGRect(x: 1, y: 1, width: 1, height: 2))
        XCTAssertEqual(e.image[1, 1], red)
        XCTAssertEqual(e.image[1, 2], blue)
        XCTAssertEqual(e.image[2, 1], white)
        XCTAssertEqual(e.image[11, 7], green)
        let committed = e.image
        e.choose(.pencil)
        XCTAssertNil(e.selection)
        XCTAssertEqual(e.image, committed)
        XCTAssertEqual(e.past.count, 1)
        e.transform { $0.rotated(quarterTurns: 1) }
        XCTAssertEqual(e.image.width, 8)
        XCTAssertEqual(e.image.height, 12)
        XCTAssertEqual(e.image[0, 11], green)
        e.undo()
        XCTAssertEqual(e.image, committed)
    }

    func testInsertedSelectionTransparencyAndClipping() {
        for opaque in [false, true] {
            let e = Editor()
            e.reset(Bitmap(width: 3, height: 2, color: green))
            e.opaque = opaque
            var tile = Bitmap(width: 2, height: 1)
            tile[0, 0] = red
            e.insert(tile)
            XCTAssertEqual(e.tool, .select)
            XCTAssertEqual(e.selection?.origin, PixelPoint(0, 0))
            XCTAssertEqual(e.image[0, 0], red)
            XCTAssertEqual(e.image[1, 0], opaque ? white : green)
            e.stroke(from: .init(0, 0), to: .init(2, 1))
            XCTAssertEqual(e.image[0, 0], green)
            XCTAssertEqual(e.image[2, 1], red)
            XCTAssertEqual(e.image.width, 3)
            e.clear()
            XCTAssertFalse(e.dirty)
        }
    }

    func testEnlargementPreservesOtherDimensionAndUndoesPasteAndResizeTogether() {
        let e = sample()
        let original = e.image
        e.background = blue
        let strip = Bitmap(width: 14, height: 1, color: red)
        e.insert(strip)
        XCTAssertEqual(e.image, original)
        XCTAssertFalse(e.canPresent)
        XCTAssertFalse(e.mayDiscard())
        e.resolvePaste(.enlarge)
        XCTAssertTrue(e.canPresent)
        XCTAssertEqual(e.image.width, 14)
        XCTAssertEqual(e.image.height, 8)
        XCTAssertEqual(e.selection?.bounds, CGRect(x: 0, y: 0, width: 14, height: 1))
        XCTAssertEqual(e.image[13, 0], red)
        XCTAssertEqual(e.image[13, 7], blue)
        XCTAssertEqual(e.image[11, 7], green)
        XCTAssertEqual(e.past, [original])
        e.undo()
        XCTAssertEqual(e.image, original)
        e.redo()
        XCTAssertEqual(e.image[13, 0], red)
    }

    func testKeepSizeClipsOversizedPasteToExistingCanvas() {
        let e = sample()
        let original = e.image
        e.insert(Bitmap(width: 1, height: 15, color: red))
        e.resolvePaste(.keepSize)
        XCTAssertEqual(e.image.width, 12)
        XCTAssertEqual(e.image.height, 8)
        XCTAssertEqual(e.image[0, 7], red)
        XCTAssertEqual(e.image[11, 7], green)
        e.undo()
        XCTAssertEqual(e.image, original)
    }

    func testCanceledOversizedPasteKeepsActiveLassoAndRedoHistory() throws {
        let e = sample()
        e.clear()
        e.undo()
        let original = e.image
        e.choose(.lasso)
        e.down(.init(0, 0), right: false, option: false, clicks: 1)
        e.drag(.init(6, 0), shift: false)
        e.drag(.init(0, 6), shift: false)
        e.up(.init(0, 0), shift: false)
        let prior = try XCTUnwrap(e.selection)
        e.insert(Bitmap(width: 20, height: 5, color: blue))
        XCTAssertFalse(e.canPresent)
        e.resolvePaste(.cancel)
        XCTAssertTrue(e.canPresent)
        e.resolvePaste(.enlarge) // A late second action must have no effect.
        XCTAssertEqual(e.image, original)
        XCTAssertEqual(e.tool, .lasso)
        XCTAssertEqual(e.selection?.origin, prior.origin)
        XCTAssertEqual(e.selection?.content, prior.content)
        XCTAssertEqual(e.selection?.underlay, prior.underlay)
        XCTAssertTrue(e.past.isEmpty)
        XCTAssertEqual(e.future.count, 1)
    }

    func testPasteRejectsOversizedCombinedAreaBeforeAllocatingOrChangingTools() {
        // Both thin inputs fit individually, but their combined rectangle exceeds 32 Mi pixels.
        let e = Editor()
        let original = Bitmap(width: 32768, height: 1, color: green)
        e.reset(original)
        e.choose(.brush)
        e.insert(Bitmap(width: 1, height: 1025, color: blue))
        e.resolvePaste(.enlarge)
        XCTAssertEqual(e.warning?.message, "The combined image is too large.")
        XCTAssertEqual(e.tool, .brush)
        XCTAssertNil(e.selection)
        XCTAssertTrue(e.image == original)
        XCTAssertFalse(e.dirty)
        XCTAssertTrue(e.past.isEmpty)
    }

    func testSelectAllAndFullCanvasClearRespectBackgroundAndUndo() {
        let e = sample()
        let source = e.image
        e.background = blue
        e.selectAll()
        XCTAssertEqual(e.selection?.content, source)
        XCTAssertEqual(e.selection?.bounds, CGRect(x: 0, y: 0, width: 12, height: 8))
        e.clear()
        XCTAssertTrue(e.image.pixels.allSatisfy { $0 == blue })
        e.undo()
        XCTAssertEqual(e.image, source)
        XCTAssertNil(e.selection)
        e.background = red
        e.clear()
        XCTAssertTrue(e.image.pixels.allSatisfy { $0 == red })
        e.undo()
        XCTAssertEqual(e.image, source)
    }
}

import PaintCore
import XCTest
@testable import Paint4Mac

/// Replay the canvas actions in Documentation/Behavior.md through the editor.
/// The engine tests separately check exact row runs for each drawing.
final class WindowsToolTests: XCTestCase {
    private let black: UInt32 = 0xff000000, white: UInt32 = 0xffffffff, red: UInt32 = 0xffff0000
    private let blank = Bitmap(width: 140, height: 100)

    func testPencilUsesThe28InitialSwatchColorsInOrder() {
        let e = editor(.pencil)
        let rows = [
            "000000 808080 800000 808000 008000 008080 000080 800080 808040 004040 0080ff 004080 4000ff 804000",
            "ffffff c0c0c0 ff0000 ffff00 00ff00 00ffff 0000ff ff00ff ffff80 00ff80 80ffff 8080ff ff0080 ff8040"
        ]
        for (y, row) in rows.enumerated() {
            for (x, rgb) in row.split(separator: " ").enumerated() {
                e.foreground = e.swatches[14 * y + x]
                e.stroke(from: .init(x * 8, y), to: .init(x * 8 + 5, y))
                XCTAssertEqual(String(format: "%06x", e.image[x * 8 + 3, y] & 0xffffff), String(rgb))
            }
        }
    }

    private func editor(_ tool: Tool) -> Editor {
        let e = Editor()
        e.reset(blank)
        e.choose(tool)
        return e
    }

    func testCurveDragPreviewsReplaceOneAnotherAndUndoAsOneEdit() {
        let e = editor(.curve)
        e.stroke(from: .init(10, 30), to: .init(70, 30))
        XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, 60)
        XCTAssertEqual(e.image[69, 30], black)
        XCTAssertEqual(e.image[70, 30], white)
        e.down(.init(40, 30), right: false, option: false, clicks: 1)
        e.drag(.init(40, 2), shift: false)
        XCTAssertEqual(e.image[40, 9], black)
        XCTAssertEqual(e.image[40, 16], white)
        XCTAssertEqual(e.image[40, 30], white)
        let preview = e.image
        e.up(.init(40, 2), shift: false)
        XCTAssertEqual(e.image, preview)
        XCTAssertTrue(e.past.isEmpty)
        e.stroke(from: .init(55, 30), to: .init(55, 60))
        XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, 62)
        XCTAssertEqual(e.image[40, 9], white)
        XCTAssertEqual(e.image[60, 39], black)
        XCTAssertEqual(e.past, [blank])
        let finished = e.image
        e.undo()
        XCTAssertEqual(e.image, blank)
        e.redo()
        XCTAssertEqual(e.image, finished)
    }

    func testWindowsCurveStationaryPressAndReturnDragStartTheSameLoop() {
        for returnDrag in [false, true] {
            let e = editor(.curve)
            e.clickCurveEndpoints = returnDrag
            e.down(.init(10, 30), right: false, option: false, clicks: 1)
            if returnDrag { e.drag(.init(70, 30), shift: false) }
            e.up(.init(10, 30), shift: false)
            e.hover(.init(40, 30))
            XCTAssertEqual(e.image, blank)
            e.click(70, 30)
            e.hover(.init(40, 2))
            var preview = blank
            for x in 10...55 { preview[x, 30] = black }
            XCTAssertEqual(e.image, preview)
            XCTAssertTrue(e.past.isEmpty)
            e.click(40, 2)
            let loop = e.image
            XCTAssertEqual(loop.pixels.filter { $0 == black }.count, 71)
            XCTAssertEqual(e.past, [blank])
            if !returnDrag {
                e.click(55, 60)
                XCTAssertEqual(e.image, loop)
                e.click(85, 60)
                var second = loop
                for x in 55...78 { second[x, 60] = black }
                XCTAssertEqual(e.image, second)
                e.cancel()
                XCTAssertEqual(e.image, loop)
            }
            e.undo()
            XCTAssertEqual(e.image, blank)
        }
    }

    func testWideCurveHasSquareEndsAndSwitchingToolsDropsUnfinishedBend() {
        for (width, count) in [(2, 64), (3, 99), (4, 136), (5, 175)] {
            let e = editor(.curve)
            e.activeSize = width
            e.stroke(from: .init(10, 20), to: .init(40, 20))
            XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, count)
            e.click(20, 4)
            e.choose(.pencil)
            XCTAssertEqual(e.image, blank)
            XCTAssertFalse(e.canUndo)
        }
    }

    func testPolygonStartsWithADragAndClosesAtTheFirstVertexOrOnToolChange() {
        for returnToStart in [false, true] {
            let e = editor(.polygon)
            e.click(5, 5)
            e.click(25, 5)
            e.click(15, 15)
            XCTAssertEqual(e.image, blank)
            e.stroke(from: .init(5, 5), to: .init(25, 5))
            XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, 20)
            e.click(15, 15)
            e.hover(.init(45, 80))
            XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, 30)
            XCTAssertEqual(e.image[10, 10], white)
            XCTAssertTrue(e.past.isEmpty)
            if returnToStart { e.click(5, 5) } else { e.choose(.pencil) }
            XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, 40)
            XCTAssertEqual(e.image[10, 10], black)
            XCTAssertEqual(e.past, [blank])
        }
    }

    func testPolygonClosingToleranceIsTwoPixelsPerAxis() {
        for (x, y, closed) in [(7, 7, true), (8, 5, false), (5, 8, false)] {
            let e = editor(.polygon)
            e.stroke(from: .init(5, 5), to: .init(25, 5))
            e.click(15, 15)
            e.click(x, y)
            XCTAssertEqual(e.past.count, closed ? 1 : 0)
            XCTAssertEqual(e.image[6, 6], closed ? black : white)
        }
    }

    func testPasteResolvesUnfinishedToolsBeforeSavingTheUnderlay() {
        for tool in [Tool.curve, .polygon] {
            let e = editor(tool)
            e.stroke(from: .init(5, 5), to: .init(25, 5))
            e.click(15, 15)
            e.insert(Bitmap(width: 1, height: 1, color: red))
            let count = tool == .curve ? 0 : 40
            XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, count)
            XCTAssertEqual(e.image[0, 0], red)
            e.undo()
            XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, count)
            XCTAssertEqual(e.image[0, 0], white)
            if tool == .polygon { e.undo() }
            XCTAssertEqual(e.image, blank)
        }
    }

    func testSelectAndFreeSelectionRemoveDifferentEdgePixels() {
        let original = Bitmap(width: 90, height: 30, color: black)
        for tool in [Tool.select, .lasso] {
            let e = editor(tool)
            e.reset(original)
            e.down(.init(5, 5), right: false, option: false, clicks: 1)
            if tool == .lasso {
                for (x, y) in [(25, 5), (25, 10), (10, 10), (10, 17)] {
                    e.drag(.init(x, y), shift: false)
                }
            }
            e.up(.init(tool == .lasso ? 5 : 25, 17), shift: false)
            e.stroke(from: .init(7, 7), to: .init(47, 7))
            var expected = original
            for y in 5...17 {
                let end = tool == .select ? 26 : (y < 10 ? 25 : (y < 17 ? 10 : 5))
                for x in 5..<end { expected[x, y] = white }
            }
            XCTAssertEqual(e.image, expected)
            e.undo()
            XCTAssertEqual(e.image, original)
        }
    }

    func testLassoSlopesInBothDirections() {
        let original = Bitmap(width: 90, height: 30, color: black)
        for reverse in [false, true] {
            let e = editor(.lasso)
            e.reset(original)
            let a = PixelPoint(25, 11), b = PixelPoint(10, 18)
            e.down(.init(5, 5), right: false, option: false, clicks: 1)
            e.drag(reverse ? b : a, shift: false)
            e.up(reverse ? a : b, shift: false)
            e.stroke(from: .init(10, 8), to: .init(50, 8))
            let rows = [5...8, 6...12, 6...15, 7...18, 7...22, 7...24,
                        8...21, 8...19, 8...17, 9...15, 9...13, 10...11]
            var expected = original
            for (row, run) in rows.enumerated() {
                for x in run { expected[x, 6 + row] = white }
            }
            XCTAssertEqual(e.image, expected)
        }
    }

    func testPencilLineAndDefaultBrushFootprints() {
        for tool in [Tool.pencil, .line] {
            let e = editor(tool)
            e.stroke(from: .init(10, 10), to: .init(30, 20))
            XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, 21)
            XCTAssertEqual(e.image[11, 10], black)
            XCTAssertEqual(e.image[11, 11], white)
            XCTAssertEqual(e.image[30, 20], black)
        }
        let e = editor(.brush)
        e.click(10, 10)
        XCTAssertEqual(e.activeSize, 4)
        XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, 12)
        XCTAssertEqual(e.image[8, 8], white)
        XCTAssertEqual(e.image[8, 9], black)
    }

    func testSecondaryEraserOnlyReplacesTheForeground() {
        let e = editor(.line)
        e.stroke(from: .init(5, 10), to: .init(35, 10))
        e.foreground = red
        e.stroke(from: .init(5, 11), to: .init(35, 11))
        e.foreground = black
        e.choose(.eraser)
        XCTAssertEqual(e.activeSize, 8)
        e.activeSize = 4
        e.click(15, 10, right: true)
        for x in 5...35 {
            XCTAssertEqual(e.image[x, 10], (13...16).contains(x) ? white : black)
            XCTAssertEqual(e.image[x, 11], red)
        }
    }

    func testFillAndPickerRestoreThePreviousToolAndButton() {
        let e = editor(.rectangle)
        e.stroke(from: .init(10, 10), to: .init(31, 31))
        e.foreground = red
        e.choose(.bucket)
        e.click(15, 15)
        XCTAssertEqual(e.image.pixels.filter { $0 == red }.count, 361)
        e.choose(.sample)
        e.click(10, 10)
        XCTAssertEqual(e.foreground, black)
        XCTAssertEqual(e.tool, .bucket)
        e.click(12, 12)
        e.choose(.pencil)
        e.choose(.sample)
        e.click(11, 11, right: true)
        XCTAssertEqual(e.background, black)
        XCTAssertEqual(e.tool, .pencil)
        e.click(34, 15, right: true)
        XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, 442)
        XCTAssertEqual(e.image[34, 15], black)
    }

    func testAirbrushUsesTheMeasuredDisks() {
        let e = editor(.spray)
        XCTAssertEqual(e.activeSize, 4)
        for radius in [4, 8, 12] {
            e.activeSize = radius
            e.click(32, 32)
            let ink = e.image.pixels.indices.filter { e.image.pixels[$0] == black }
            XCTAssertFalse(ink.isEmpty)
            XCTAssertLessThanOrEqual(ink.count, 10)
            for i in ink {
                let dx = i % blank.width - 32, dy = i / blank.width - 32
                XCTAssertLessThanOrEqual(dx * dx + dy * dy, radius * radius)
            }
            e.undo()
            XCTAssertEqual(e.image, blank)
        }
    }

    func testMagnifierButtonsRememberTheChosenScaleAndReturnToPencil() {
        let e = editor(.pencil)
        for scale in [2, 6, 8] {
            e.choose(.zoom)
            e.useMagnifier(scale)
            XCTAssertEqual(e.zoom, scale)
            XCTAssertEqual(e.tool, .pencil)
            XCTAssertNil(e.zoomAnchor)
            e.choose(.zoom)
            e.click(45, 28)
            XCTAssertEqual(e.zoom, 1)
            XCTAssertEqual(e.tool, .pencil)
            e.choose(.zoom)
            e.click(76, 33, right: true)
            XCTAssertEqual(e.zoom, scale)
            XCTAssertEqual(e.zoomAnchor, .init(76, 33))
            XCTAssertEqual(e.tool, .pencil)
        }
        for _ in 0..<2 {
            e.choose(.zoom)
            e.useMagnifier(1)
            XCTAssertEqual(e.tool, .pencil)
            XCTAssertEqual(e.zoom, 1)
        }
        e.choose(.zoom)
        e.click(32, 24)
        XCTAssertEqual(e.zoom, 8)
        XCTAssertFalse(e.canUndo)
        XCTAssertEqual(e.image, blank)
    }

    func testTextDragDefinesBoundsAndMultilineInsertionIsOneEdit() {
        let e = editor(.text)
        e.stroke(from: .init(10, 10), to: .init(115, 56))
        XCTAssertNil(e.dialog)
        XCTAssertEqual(e.textBox, CGRect(x: 10, y: 10, width: 106, height: 47))
        XCTAssertEqual(e.textDraft?.dialog, .text)
        XCTAssertEqual(e.textDraft?.size, "11", "8 pt at 96 pixels per inch")
        e.textDraft?.text = "hi\nhi"
        XCTAssertEqual(e.image, blank)
        XCTAssertTrue(e.past.isEmpty)
        e.choose(.pencil)
        XCTAssertNil(e.textDraft)
        XCTAssertEqual(e.tool, .pencil)
        let painted = e.image
        let ink = painted.pixels.indices.filter { painted.pixels[$0] != white }
        XCTAssertEqual(ink.count, 46)
        XCTAssertEqual(ink.map { $0 % blank.width }.min(), 12)
        XCTAssertEqual(ink.map { $0 % blank.width }.max(), 18)
        XCTAssertEqual(Set(ink.map { $0 / blank.width }), Set(13...20).union(27...34))
        XCTAssertEqual(Set(painted.pixels), [black, white])
        XCTAssertEqual(e.past, [blank])
        e.undo()
        XCTAssertEqual(e.image, blank)
        e.redo()
        XCTAssertEqual(e.image, painted)
    }

    func testTextBoxMinimumAndLineGrowth() {
        let e = editor(.text)
        e.click(10, 10)
        XCTAssertEqual(e.textInterior, CGRect(x: 10, y: 10, width: 25, height: 14))
        e.textDraft?.text = String(repeating: "hi", count: 10)
        XCTAssertEqual(e.textInterior?.height, 70)
        e.textDraft?.text += "\nhi"
        XCTAssertEqual(e.textInterior?.height, 84)
        e.choose(.pencil)
        let rows = Set(e.image.pixels.indices.filter { e.image.pixels[$0] == black }.map { $0 / blank.width })
        for line in 0..<6 {
            let first = 13 + line * 14
            XCTAssertTrue(rows.isSuperset(of: first...(first + 7)))
        }
        XCTAssertEqual(rows.count, 48)
        e.undo()
        XCTAssertEqual(e.image, blank)
    }

    func testOpaqueTextUsesTheLiveColorsAndExcludesTheFarEdges() {
        for right in [false, true] {
            let e = editor(.text)
            e.background = red
            e.opaque = true
            e.stroke(from: .init(115, 56), to: .init(10, 10), right: right)
            e.textDraft?.text = "hi\nhi"
            e.choose(.pencil)
            XCTAssertEqual(e.image.pixels.filter { $0 == black }.count, 46)
            XCTAssertEqual(e.image.pixels.filter { $0 == red }.count, 4784)
            XCTAssertEqual(e.image[114, 55], red)
            XCTAssertEqual(e.image[115, 55], white)
            XCTAssertEqual(e.image[114, 56], white)
            e.undo()
            e.choose(.text)
            e.stroke(from: .init(10, 10), to: .init(115, 56), right: right)
            e.textDraft?.text = "hi\nhi\nhi\nhi\nhi"
            e.foreground = 0xff00ff00
            e.background = 0xff0000ff
            XCTAssertEqual(e.textInterior, CGRect(x: 10, y: 10, width: 105, height: 74))
            e.choose(.pencil)
            XCTAssertEqual(e.image.pixels.filter { $0 == e.foreground }.count, 115)
            XCTAssertEqual(e.image.pixels.filter { $0 == e.background }.count, 7655)
        }
    }

    func testOutsideClickCommitsTextWithoutOpeningAnotherDraft() {
        let e = editor(.text)
        e.stroke(from: .init(10, 10), to: .init(115, 56))
        e.textDraft?.text = "hi"
        e.click(120, 70)
        XCTAssertNil(e.textDraft)
        XCTAssertNil(e.dialog)
        XCTAssertEqual(e.tool, .text)
        XCTAssertEqual(e.image[120, 70], white)
        XCTAssertNotEqual(e.image, blank)
        XCTAssertEqual(e.past, [blank])
        e.undo()
        XCTAssertEqual(e.image, blank)
    }

    func testCancelInlineTextPreservesUndoAndRedo() {
        let e = editor(.pencil)
        e.click(2, 2)
        let first = e.image
        e.click(4, 4)
        let second = e.image
        e.undo()
        e.choose(.text)
        e.stroke(from: .init(10, 10), to: .init(115, 56))
        e.textDraft?.text = "hi"
        XCTAssertFalse(e.canUndo)
        XCTAssertFalse(e.canRedo)
        e.undo()
        XCTAssertEqual(e.image, first)
        e.redo()
        XCTAssertEqual(e.image, first)
        XCTAssertEqual(e.textDraft?.text, "hi")
        e.cancel()
        XCTAssertNil(e.textDraft)
        XCTAssertTrue(e.canPresent)
        XCTAssertEqual(e.image, first)
        XCTAssertEqual(e.past, [blank])
        XCTAssertEqual(e.future, [second])
        e.redo()
        XCTAssertEqual(e.image, second)
    }

    func testInlineTextBlocksDocumentReplacementAndCloseEvenOnCleanCanvas() throws {
        let e = editor(.text)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".bmp")
        try Bitmap(width: 2, height: 2, color: red).bmpData().write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        e.files.recordRecent = { _ in XCTFail("Unexpected recent document") }
        e.files.confirmChanges = { _ in XCTFail("Unexpected save prompt"); return .cancel }
        e.stroke(from: .init(10, 10), to: .init(115, 56))
        e.textDraft?.text = "hi"
        XCTAssertFalse(e.dirty)
        XCTAssertFalse(e.canPresent)
        XCTAssertFalse(e.mayDiscard())
        XCTAssertFalse(e.openExternal(file))
        e.newImage()
        XCTAssertNil(e.url)
        XCTAssertEqual(e.image, blank)
        XCTAssertEqual(e.textDraft?.text, "hi")
        e.cancel()
        XCTAssertTrue(e.mayDiscard())
    }

    func testInvalidInlineTextStaysEditableUntilCorrected() {
        let e = editor(.text)
        e.stroke(from: .init(10, 10), to: .init(115, 56))
        e.textDraft?.text = "hi"
        e.textDraft?.size = "0"
        e.choose(.pencil)
        XCTAssertEqual(e.tool, .text)
        e.click(120, 70)
        XCTAssertEqual(e.textDraft?.text, "hi")
        XCTAssertEqual(e.textDraft?.size, "0")
        XCTAssertFalse(e.canPresent)
        XCTAssertEqual(e.image, blank)
        XCTAssertTrue(e.past.isEmpty)
        e.textDraft?.size = "11"
        e.choose(.pencil)
        XCTAssertEqual(e.tool, .pencil)
        XCTAssertNil(e.textDraft)
        XCTAssertNotEqual(e.image, blank)
        XCTAssertEqual(e.past, [blank])
    }
}

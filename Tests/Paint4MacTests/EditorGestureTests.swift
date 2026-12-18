import XCTest
import PaintCore
@testable import Paint4Mac

/// Exercise the same down, drag and up sequence as Paper, without opening a window.
extension Editor {
    func click(_ x: Int, _ y: Int, right: Bool = false, clicks: Int = 1) {
        let p = PixelPoint(x, y)
        down(p, right: right, option: false, clicks: clicks)
        up(p, shift: false)
    }

    func stroke(from a: PixelPoint, to b: PixelPoint, right: Bool = false, shift: Bool = false, option: Bool = false) {
        down(a, right: right, option: option, clicks: 1)
        drag(b, shift: shift)
        up(b, shift: shift)
    }
}

final class EditorGestureTests: XCTestCase {
    private let white: UInt32 = 0xffffffff, black: UInt32 = 0xff000000
    private let red: UInt32 = 0xffff0000, blue: UInt32 = 0xff0000ff
    private let blank = Bitmap(width: 16, height: 12)

    private func canvas(_ tool: Tool) -> Editor {
        let e = Editor()
        e.reset(blank)
        e.choose(tool)
        e.foreground = red
        e.background = blue
        return e
    }

    func testFreshDocument() {
        let e = Editor()
        XCTAssertEqual(e.image.width, 640)
        XCTAssertEqual(e.image.height, 480)
        XCTAssertTrue(e.image.pixels.allSatisfy { $0 == white })
        XCTAssertEqual(e.tool, .pencil)
        XCTAssertEqual(e.palette.count, 28)
        XCTAssertEqual(e.foreground, black)
        XCTAssertEqual(e.background, white)
        XCTAssertEqual(e.zoom, 1)
        XCTAssertFalse(e.opaque)
        XCTAssertFalse(e.dirty)
        XCTAssertEqual(e.title, "Untitled")
        XCTAssertTrue(e.mayDiscard())
    }

    func testPencilClipsContinuousStrokeAndCommitsOnlyOnceOnRelease() {
        let e = canvas(.pencil)
        e.click(-1, 0)
        XCTAssertFalse(e.dirty)
        let revision = e.revision
        e.down(.init(0, 0), right: true, option: false, clicks: 1)
        e.drag(.init(7, 0), shift: false)
        e.drag(.init(7, 5), shift: false)
        XCTAssertTrue(e.past.isEmpty)
        e.up(.init(20, 5), shift: false)
        for x in 0...7 { XCTAssertEqual(e.image[x, 0], blue) }
        for y in 0...5 { XCTAssertEqual(e.image[7, y], blue) }
        for x in 7..<16 { XCTAssertEqual(e.image[x, 5], blue) }
        XCTAssertEqual(e.image[6, 2], white)
        XCTAssertEqual(e.past, [blank])
        XCTAssertGreaterThan(e.revision, revision)
        XCTAssertTrue(e.dirty)
        e.undo()
        XCTAssertEqual(e.image, blank)
        XCTAssertFalse(e.dirty)
        e.redo()
        XCTAssertEqual(e.image[15, 5], blue)
    }

    func testHistoryLimitNoOpAndBranchAfterUndo() {
        let e = canvas(.pencil)
        for x in 0..<4 { e.click(x, 0) }
        XCTAssertEqual(e.past.count, 3)
        for _ in 0..<4 { e.undo() }
        XCTAssertEqual(Array(e.image.pixels.prefix(4)), [red, white, white, white])
        e.click(0, 0)
        XCTAssertEqual(e.future.count, 3, "Drawing an identical pixel keeps redo available")
        e.redo()
        XCTAssertEqual(e.image[1, 0], red)
        e.click(5, 0)
        e.redo()
        XCTAssertTrue(e.future.isEmpty)
        XCTAssertEqual(e.image[2, 0], white)
        XCTAssertEqual(e.image[5, 0], red)
    }

    func testBrushAndEraserHaveIndependentSizesAndReplacementColors() {
        let e = canvas(.brush)
        e.activeSize = 3
        e.brushTip = .square
        e.click(4, 4)
        XCTAssertEqual(e.image.pixels.filter { $0 == red }.count, 9)
        e.choose(.eraser)
        e.activeSize = 5
        e.click(4, 4, right: true)
        XCTAssertEqual(e.image.pixels.filter { $0 == blue }.count, 9)
        XCTAssertEqual(e.image[2, 2], white)
        e.click(4, 4)
        XCTAssertEqual(e.image[2, 2], blue)
        e.choose(.brush)
        XCTAssertEqual(e.activeSize, 3)
        e.choose(.eraser)
        XCTAssertEqual(e.activeSize, 5)
    }

    func testSprayTapPaintsInsideRadiusAndIsUndoable() {
        let e = canvas(.spray)
        e.activeSize = 3
        e.click(7, 5, right: true)
        XCTAssertTrue(e.image.pixels.contains(blue))
        for (i, color) in e.image.pixels.enumerated() where color != white {
            let dx = i % e.image.width - 7, dy = i / e.image.width - 5
            XCTAssertLessThanOrEqual(dx * dx + dy * dy, 9)
        }
        e.undo()
        XCTAssertEqual(e.image, blank)
    }

    func testFillUsesConnectedRegionAndPickerRestoresPreviousTool() {
        let e = canvas(.line)
        e.stroke(from: .init(4, 0), to: .init(4, 11))
        e.choose(.bucket)
        e.click(3, 4, right: true)
        XCTAssertEqual(e.image[0, 11], blue)
        XCTAssertEqual(e.image[4, 0], red)
        XCTAssertEqual(e.image[5, 4], white)
        e.choose(.sample)
        e.click(2, 0)
        XCTAssertEqual(e.foreground, blue)
        XCTAssertEqual(e.tool, .bucket)
        e.choose(.sample)
        e.click(4, 3, right: true)
        XCTAssertEqual(e.background, red)
        XCTAssertEqual(e.tool, .bucket)
        XCTAssertEqual(e.past.count, 2)
    }

    func testMagnifierTogglesFourTimesAndRestoresTheDrawingTool() {
        let e = canvas(.pencil)
        for right in [false, true] {
            e.choose(.zoom)
            e.click(5, 6, right: right)
            XCTAssertEqual(e.zoom, 4)
            XCTAssertEqual(e.zoomAnchor, PixelPoint(5, 6))
            XCTAssertEqual(e.tool, .pencil)
            e.choose(.zoom)
            e.click(7, 2, right: right)
            XCTAssertEqual(e.zoom, 1)
            XCTAssertEqual(e.zoomAnchor, PixelPoint(7, 2))
            XCTAssertEqual(e.tool, .pencil)
        }
        XCTAssertTrue(e.past.isEmpty)
        XCTAssertFalse(e.dirty)
    }

    func testPreviewReplacesLastLineAndCancelsWithoutLosingPriorEdit() {
        let e = canvas(.line)
        e.stroke(from: .init(0, 1), to: .init(9, 3), shift: true)
        XCTAssertEqual(e.image[9, 1], red)
        XCTAssertEqual(e.image[9, 3], white)
        let committed = e.image
        e.down(.init(2, 3), right: false, option: false, clicks: 1)
        e.drag(.init(7, 3), shift: false)
        XCTAssertEqual(e.image[7, 3], red)
        e.drag(.init(2, 7), shift: false)
        XCTAssertEqual(e.image[7, 3], white)
        XCTAssertEqual(e.image[2, 7], red)
        e.cancel()
        XCTAssertEqual(e.image, committed)
        XCTAssertEqual(e.past, [blank])
        e.undo()
        XCTAssertEqual(e.image, blank)
    }

    func testShapeFillStylesAndShiftConstrainedRectangle() {
        for tool in [Tool.rectangle, .ellipse, .rounded] {
            for mode in FillMode.allCases {
                let e = canvas(tool)
                e.fill = mode
                e.stroke(from: .init(1, 1), to: .init(9, 9), right: true)
                XCTAssertEqual(e.image[5, 1], mode == .solid ? red : blue, tool.rawValue)
                XCTAssertEqual(e.image[5, 5], mode == .outline ? white : red)
                XCTAssertEqual(e.image[1, 1], tool == .rectangle ? (mode == .solid ? red : blue) : white)
                XCTAssertEqual(e.past, [blank])
            }
        }
        let e = canvas(.rectangle)
        e.stroke(from: .init(2, 2), to: .init(8, 4), shift: true)
        XCTAssertEqual(e.image[3, 3], red)
        XCTAssertEqual(e.image[5, 7], white)
        XCTAssertEqual(e.image[5, 8], white)
        XCTAssertEqual(e.image[5, 4], white)
    }

    func testOpenPolygonDoesNotFollowHoverAndDoubleClickClosesOnce() {
        let e = canvas(.polygon)
        e.fill = .both
        e.click(1, 1)
        e.hover(.init(12, 1))
        XCTAssertEqual(e.image, blank)
        XCTAssertFalse(e.canUndo)
        e.stroke(from: .init(1, 1), to: .init(8, 1))
        e.click(1, 8)
        XCTAssertEqual(e.image[1, 4], white)
        XCTAssertEqual(e.image[2, 2], white)
        XCTAssertTrue(e.past.isEmpty)
        e.click(1, 8, clicks: 2)
        XCTAssertEqual(e.image[12, 1], white)
        XCTAssertEqual(e.image[1, 4], red)
        XCTAssertEqual(e.image[2, 2], blue)
        XCTAssertEqual(e.past, [blank])
        e.undo()
        XCTAssertEqual(e.image, blank)
    }

    func testCurveTwoClicksSetBothEndpointsBeforeEitherBend() {
        let e = canvas(.curve)
        let paper = Bitmap(width: 80, height: 64)
        e.reset(paper)
        e.click(10, 30)
        e.hover(.init(50, 20))
        XCTAssertEqual(e.image[10, 30], red)
        XCTAssertEqual(e.image.pixels.filter { $0 == red }.count, 1)
        e.click(70, 30)
        let columns = (0..<paper.width).filter { e.image[$0, 30] == red }
        XCTAssertEqual(columns, Array(10...70))
        XCTAssertEqual(e.image.pixels.filter { $0 == red }.count, 61)
        XCTAssertTrue(e.past.isEmpty)

        e.click(40, 2)
        XCTAssertEqual(e.image[40, 9], red)
        XCTAssertEqual(e.image[40, 30], white)
        XCTAssertEqual(e.image[10, 30], red)
        XCTAssertEqual(e.image[70, 30], red)
        XCTAssertTrue(e.past.isEmpty)

        e.click(55, 60)
        XCTAssertEqual(e.image[60, 39], red)
        XCTAssertEqual(e.image[40, 9], white)
        XCTAssertEqual(e.image[10, 30], red)
        XCTAssertEqual(e.image[70, 30], red)
        XCTAssertEqual(e.past.count, 1)
        let finished = e.image
        e.undo()
        XCTAssertEqual(e.image, paper)
        e.redo()
        XCTAssertEqual(e.image, finished)
    }

    func testCurveEndpointUsesReleaseAndReplacesThePreviousPreview() {
        let e = canvas(.curve)
        e.click(2, 6)
        e.down(.init(13, 1), right: false, option: false, clicks: 1)
        XCTAssertEqual(e.image[13, 1], red)
        e.drag(.init(3, 10), shift: false)
        XCTAssertEqual(e.image[13, 1], white)
        e.up(.init(11, 6), shift: false)
        XCTAssertEqual(e.image[3, 10], white)
        for x in 2...11 { XCTAssertEqual(e.image[x, 6], red) }
        XCTAssertEqual(e.image.pixels.filter { $0 == red }.count, 10)
        e.choose(.pencil)
        XCTAssertEqual(e.image, blank)
        XCTAssertFalse(e.canUndo)

        // A release at a new pixel is a drag even if no motion event arrived.
        e.choose(.curve)
        e.down(.init(2, 6), right: false, option: false, clicks: 1)
        e.up(.init(11, 6), shift: false)
        XCTAssertEqual(e.image.pixels.filter { $0 == red }.count, 9)
        e.click(4, 0)
        e.click(10, 11)
        XCTAssertEqual(e.past, [blank])
    }

    func testCurveClickedEndpointsInEitherDirectionAndAtTheCanvasEdges() {
        let e = canvas(.curve)
        for width in 1...5 {
            e.stroke = width
            for (a, b) in [(PixelPoint(15, 11), PixelPoint(0, 0)),
                           (PixelPoint(0, 0), PixelPoint(15, 11)),
                           (PixelPoint(4, 11), PixelPoint(4, 0)),
                           (PixelPoint(1, 0), PixelPoint(0, 0))] {
                e.click(a.x, a.y, right: true)
                e.click(b.x, b.y, right: true)
                var line = blank
                line.line(a, b, color: blue, size: width, tip: .square)
                XCTAssertEqual(e.image, line)
                e.cancel()
                XCTAssertEqual(e.image, blank)
                XCTAssertFalse(e.canUndo)
            }
        }
    }

    func testCurveCancelWhileWaitingForEndpointPreservesHistory() {
        let e = canvas(.pencil)
        e.click(3, 5)
        let previous = e.image
        e.undo()
        e.choose(.curve)
        for cancel in [e.cancel, e.undo, { e.choose(.brush) }] {
            e.click(1, 6)
            cancel()
            XCTAssertEqual(e.image, blank)
            XCTAssertEqual(e.future, [previous])
            XCTAssertFalse(e.canUndo)
            e.choose(.curve)
        }
        e.click(4, 8)
        e.click(9, 8)
        XCTAssertEqual(e.image.pixels.filter { $0 == red }.count, 6)
        XCTAssertEqual(e.image[1, 6], white)
        e.cancel()
        e.redo()
        XCTAssertEqual(e.image, previous)
    }

    func testCurveCommitsAfterTwoBendsAndUndoCancelsAnUnfinishedCurve() {
        let e = canvas(.curve)
        e.stroke(from: .init(1, 6), to: .init(13, 6))
        let straight = e.image
        e.click(4, 0)
        let bent = e.image
        XCTAssertNotEqual(bent, straight)
        XCTAssertTrue(e.past.isEmpty)
        e.click(10, 11)
        let curve = e.image
        XCTAssertNotEqual(curve, bent)
        XCTAssertEqual(curve[1, 6], red)
        XCTAssertEqual(curve[12, 7], red)
        XCTAssertEqual(curve[13, 6], white)
        XCTAssertEqual(e.past, [blank])
        e.stroke(from: .init(1, 9), to: .init(13, 9))
        e.undo()
        XCTAssertEqual(e.image, curve)
        e.undo()
        XCTAssertEqual(e.image, blank)
    }
}

import PaintCore
import XCTest
@testable import Paint4Mac

/// Gestures observed through the Windows 95 UI. See Documentation/Behavior.md.
final class WindowsInputTests: XCTestCase {
    private let ink: UInt32 = 0xff000000, white: UInt32 = 0xffffffff, red: UInt32 = 0xffff0000
    private let blank = Bitmap(width: 180, height: 100)

    private func editor(_ tool: Tool, image: Bitmap? = nil) -> Editor {
        let e = Editor()
        e.reset(image ?? blank)
        e.choose(tool)
        return e
    }

    func testPickerPreviewsAndSamplesAtReleaseWithEitherButton() {
        var original = blank
        original[10, 25] = ink
        original[25, 25] = red
        for right in [true, false] {
            let e = editor(.pencil, image: original)
            e.choose(.sample)
            e.down(.init(10, 25), right: right, option: false, clicks: 1)
            XCTAssertEqual(e.samplePreview, ink)
            e.drag(.init(25, 25), shift: false)
            XCTAssertEqual(e.samplePreview, red)
            XCTAssertEqual(e.foreground, ink)
            XCTAssertEqual(e.background, white)
            XCTAssertEqual(e.tool, .sample)
            e.up(.init(25, 25), shift: false)
            XCTAssertNil(e.samplePreview)
            XCTAssertEqual(e.tool, .pencil)
            XCTAssertEqual(e.image, original)
            XCTAssertFalse(e.canUndo)
            e.click(90, 15, right: right)
            XCTAssertEqual(e.image[90, 15], red)
            e.choose(.sample)
            e.down(.init(25, 25), right: right, option: false, clicks: 1)
            e.up(.init(10, 25), shift: false)
            XCTAssertEqual(right ? e.background : e.foreground, ink)
        }
    }

    func testFillUsesOnlyThePressedRegionEvenWhenDraggedAcrossAWall() {
        var original = blank
        for (x,y) in [(15,14), (14,15), (16,15), (15,16)] { original[x, y] = ink }
        for right in [false, true] {
            let e = editor(.bucket, image: original)
            if right { e.background = red } else { e.foreground = red }
            e.down(.init(15, 15), right: right, option: false, clicks: 1)
            original[15, 15] = red
            XCTAssertEqual(e.image, original)
            e.drag(.init(60, 40), shift: false)
            e.up(.init(60, 40), shift: false)
            XCTAssertEqual(e.image, original)
            original[15, 15] = white
            XCTAssertEqual(e.past, [original])
        }
    }

    func testMagnifierDragAnchorsAtThePressAndNeverPaintsWithTheRestoredBrush() {
        let e = editor(.brush)
        e.choose(.zoom)
        e.down(.init(45, 34), right: false, option: false, clicks: 1)
        XCTAssertEqual(e.zoom, 4)
        e.drag(.init(150, 90), shift: false)
        e.up(.init(150, 90), shift: false)
        XCTAssertEqual(e.zoomAnchor, .init(45, 34))
        XCTAssertEqual(e.tool, .brush)
        XCTAssertEqual(e.image, blank)
        XCTAssertFalse(e.canUndo)
    }

    func testVerticalTextDragCommitsOneLineOnOutsideClickAndEscapeDiscardsIt() {
        let e = editor(.text)
        for cancel in [true, false] {
            e.stroke(from: .init(10, 10), to: .init(10, 60))
            e.textDraft?.text = "hi"
            if cancel { e.cancel() } else { e.click(110, 90) }
            XCTAssertNil(e.textDraft)
            XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, cancel ? 0 : 23)
            XCTAssertEqual(e.past.count, cancel ? 0 : 1)
        }
    }

    func testSeparateClicksDoNotMakeAnEdge() {
        for tool in [Tool.line, .rectangle, .ellipse, .rounded, .polygon] {
            let e = editor(tool)
            e.click(5, 5)
            e.hover(.init(12, 10))
            e.click(12, 10)
            var expected = blank
            if tool == .line { expected[5, 5] = ink; expected[12, 10] = ink }
            XCTAssertEqual(e.image, expected, tool.rawValue)
        }
    }

    func testSingleMoveAndShiftStrokes() {
        for (tool, counts) in [(Tool.pencil, [1, 2, 3, 21]), (.brush, [12, 16, 22, 106]),
                               (.eraser, [64, 72, 88, 280])] {
            for (index, delta) in [(0, 0), (1, 0), (2, 1), (20, 7)].enumerated() {
                for shift in [false, true] {
                    let e = editor(tool)
                    if tool == .eraser { e.background = ink }
                    e.stroke(from: .init(10, 10), to: .init(10 + delta.0, 10 + delta.1), shift: shift)
                    let expected = tool == .pencil && shift ? [1, 2, 2, 8] : counts
                    XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, expected[index], tool.rawValue)
                }
            }
        }
    }

    func testShiftPencilLocksOnFirstMotionResetsOnFreeMotionAndIgnoresStationaryRelease() {
        let e = editor(.pencil)
        let a = PixelPoint(10, 10)
        e.down(a, right: false, option: false, clicks: 1)
        e.drag(.init(11, 10), shift: true)
        e.drag(.init(40, 24), shift: true)
        var expected = blank
        for x in 10...40 { expected[x, 10] = ink }
        XCTAssertEqual(e.image, expected)
        e.drag(.init(41, 10), shift: false)
        e.drag(.init(61, 17), shift: true)
        for i in 0...7 { expected[41+i, 10+i] = ink }
        XCTAssertEqual(e.image, expected)
        e.up(.init(61, 17), shift: false)
        XCTAssertEqual(e.image, expected)
        XCTAssertEqual(e.past, [blank])
        e.undo()
        e.down(a, right: false, option: false, clicks: 1)
        e.drag(.init(16, 16), shift: true)
        e.drag(.init(0, 32), shift: true)
        e.up(.init(0, 32), shift: true)
        XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, 23)
        XCTAssertEqual(e.image[32, 32], ink)
        e.undo()
        e.background = red
        e.down(.init(30, 30), right: true, option: false, clicks: 1)
        e.drag(.init(24, 36), shift: true)
        e.drag(.init(10, 22), shift: true)
        e.up(.init(10, 22), shift: true)
        expected = blank
        for i in -6...8 { expected[30+i, 30-i] = red }
        XCTAssertEqual(e.image, expected)
    }

    func testLongStrokeInOneMoveCoversEveryMeasuredColumn() {
        let canvas = Bitmap(width: 400, height: 60)
        for (tool, count, columns) in [(Tool.pencil, 355, 25...379), (.brush, 1444, 23...380),
                                       (.eraser, 2960, 21...382)] {
            let e = editor(tool, image: canvas)
            if tool == .eraser { e.background = ink }
            e.stroke(from: .init(25, 30), to: .init(379, 38))
            let indices = e.image.pixels.indices.filter { e.image.pixels[$0] == ink }
            XCTAssertEqual(indices.count, count, tool.rawValue)
            XCTAssertEqual(Set(indices.map { $0 % canvas.width }), Set(columns), tool.rawValue)
        }
    }

    func testAirbrushLongJumpHasNoInterpolatedSpray() {
        for radius in [4, 8, 12] {
            let e = editor(.spray)
            e.activeSize = radius
            e.background = red
            e.stroke(from: .init(50, 25), to: .init(142, 40), right: true, shift: true)
            let xs = e.image.pixels.indices.filter { e.image.pixels[$0] == red }.map { $0 % blank.width }
            XCTAssertTrue(xs.contains { $0 <= 62 })
            XCTAssertTrue(xs.contains { $0 >= 130 })
            XCTAssertFalse(xs.contains { (63...129).contains($0) })
        }
    }

    func testOppositeButtonDuringADragCancelsAndPreservesHistory() {
        for tool in [Tool.line, .rectangle, .ellipse, .rounded, .polygon, .pencil, .brush,
                     .eraser, .spray, .bucket, .sample] {
            for right in [true, false] {
                let e = editor(.pencil)
                if tool == .eraser { e.click(10, 10) } else { e.click(1, 1) }
                let original = e.image
                e.background = red
                e.choose(tool)
                if tool == .polygon { e.stroke(from: .init(5, 5), to: .init(45, 5)) }
                e.down(.init(10, 10), right: right, option: false, clicks: 1)
                e.drag(.init(45, 25), shift: false)
                if tool != .sample { XCTAssertNotEqual(e.image, original, tool.rawValue) }
                e.down(.init(45, 25), right: !right, option: false, clicks: 1)
                e.drag(.init(55, 55), shift: false)
                e.up(.init(55, 55), shift: false)
                e.up(.init(55, 55), shift: false)
                XCTAssertEqual(e.image, original, tool.rawValue)
                XCTAssertEqual(e.tool, tool)
                XCTAssertEqual(e.past, [blank])
                e.undo()
                XCTAssertEqual(e.image, blank)
            }
        }
    }

    func testShortDragsAndReturnToStart() {
        let moves = [(0, 0), (1, 0), (1, 1), (2, 1), (2, 2), (3, 3), (0, 20)]
        for (tool, counts) in [(Tool.line, [1, 2, 2, 3, 3, 4, 21]), (.rectangle, [0, 0, 0, 2, 4, 8, 0]),
                               (.ellipse, [0, 0, 0, 0, 4, 4, 0]), (.rounded, [0, 0, 0, 0, 4, 4, 0])] {
            for (index, delta) in moves.enumerated() {
                let e = editor(tool)
                let a = PixelPoint(10, 10)
                e.down(a, right: false, option: false, clicks: 1)
                e.drag(.init(30, 20), shift: false)
                e.up(a.offset(delta.0, delta.1), shift: false)
                XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, counts[index], tool.rawValue)
            }
        }
    }

    func testPreviewsReplacePriorEdgesAndMatchRelease() {
        for (tool, first, second) in [(Tool.line, 31, 56), (.rectangle, 86, 176), (.ellipse, 66, 128),
                                      (.rounded, 70, 156), (.polygon, 30, 55)] {
            let e = editor(tool)
            e.down(.init(10, 10), right: false, option: false, clicks: 1)
            e.drag(.init(40, 25), shift: false)
            XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, first, tool.rawValue)
            e.drag(.init(65, 45), shift: false)
            let preview = e.image
            XCTAssertEqual(preview.pixels.filter { $0 == ink }.count, second, tool.rawValue)
            XCTAssertTrue(e.past.isEmpty)
            e.up(.init(65, 45), shift: false)
            XCTAssertEqual(e.image, preview)
        }
    }

    func testConstrainedLineThresholdAndDiagonalLength() {
        let boundary = editor(.line, image: Bitmap(width: 501, height: 289))
        boundary.stroke(from: .init(0, 0), to: .init(500, 207), shift: true)
        XCTAssertEqual(boundary.image[288, 288], ink)
        XCTAssertEqual(boundary.image[288, 0], white)
        let start = PixelPoint(24, 24)
        for (x, y, dx, dy) in [(17,7,17,0), (12,5,8,8), (9,24,0,24), (10,24,17,17),
                               (-24,13,-18,18), (-11,-24,-17,-17), (29,12,29,0),
                               (70,29,49,49), (99,41,70,70), (100,41,100,0)] {
            let e = editor(.line)
            e.stroke(from: start, to: start.offset(x, y), shift: true)
            var expected = blank
            for i in 0...max(abs(dx), abs(dy)) {
                expected[start.x + i * dx.signum(), start.y + i * dy.signum()] = ink
            }
            XCTAssertEqual(e.image, expected, "Shift Line \(x), \(y)")
        }
    }

    func testShiftShapesFitTheShorterSideInBothDirections() {
        for tool in [Tool.rectangle, .ellipse, .rounded] {
            for (dx, dy, square, curved) in [(20,0,0,0), (20,1,0,0), (20,6,20,16),
                                             (11,20,40,28), (-20,-8,28,20), (8,-20,28,20)] {
                let e = editor(tool)
                let start = PixelPoint(25, 25)
                e.stroke(from: start, to: start.offset(dx, dy), shift: true)
                let length = min(abs(dx), abs(dy))
                let indices = e.image.pixels.indices.filter { e.image.pixels[$0] == ink }
                XCTAssertEqual(indices.count, tool == .rectangle ? square : curved, tool.rawValue)
                if length > 1 {
                    let xs = indices.map { $0 % blank.width }, ys = indices.map { $0 / blank.width }
                    XCTAssertEqual(xs.min(), dx < 0 ? 25 - length : 25)
                    XCTAssertEqual(xs.max(), dx < 0 ? 24 : 24 + length)
                    XCTAssertEqual(ys.min(), dy < 0 ? 25 - length : 25)
                    XCTAssertEqual(ys.max(), dy < 0 ? 24 : 24 + length)
                }
            }
        }
    }

    func testPolygonTinyFirstEdgeTwoPointFinishAndCloseTolerance() {
        let e = editor(.polygon)
        for (x, y) in [(16,15), (16,16), (17,15), (17,17)] {
            e.stroke(from: .init(15, 15), to: .init(x, y))
            e.click(40, 15)
            XCTAssertEqual(e.image, blank)
            XCTAssertFalse(e.canUndo)
        }
        e.stroke(from: .init(15, 15), to: .init(18, 15))
        XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, 3)
        e.choose(.pencil)
        XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, 4)
        e.undo()
        e.choose(.polygon)
        for (x, y, count) in [(15,15,0), (16,16,0), (15,17,37), (17,17,36)] {
            e.stroke(from: .init(15, 15), to: .init(35, 15))
            e.click(x, y)
            XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, count)
            XCTAssertEqual(e.past.count, count == 0 ? 0 : 1)
            e.undo()
        }
        e.stroke(from: .init(15, 15), to: .init(35, 15))
        e.click(35, 35)
        e.click(15, 17)
        XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, 62)
        XCTAssertEqual(e.image[15, 17], ink)
        XCTAssertEqual(e.past, [blank])
    }

    func testPolygonShiftUsesLastVertexAndButtonRecolorsWholePreview() {
        let e = editor(.polygon)
        e.stroke(from: .init(10, 20), to: .init(34, 30), shift: true)
        XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, 17)
        XCTAssertEqual(e.image[26, 36], ink)
        e.down(.init(55, 42), right: false, option: false, clicks: 1, shift: true)
        XCTAssertEqual(e.image[54, 37], ink)
        let preview = e.image
        e.up(.init(55, 42), shift: true)
        XCTAssertEqual(e.image, preview)
        XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, 45)
        XCTAssertEqual(e.image[54, 37], ink)
        e.cancel()
        e.background = red
        e.stroke(from: .init(15, 15), to: .init(35, 15))
        e.click(35, 35, right: true)
        XCTAssertEqual(e.image.pixels.filter { $0 == red }.count, 40)
        XCTAssertFalse(e.image.pixels.contains(ink))
        e.click(15, 15)
        XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, 60)
        XCTAssertFalse(e.image.pixels.contains(red))
        XCTAssertEqual(e.past, [blank])
    }

    private func selectMotif(_ e: Editor, _ tool: Tool) {
        e.down(.init(5, 5), right: false, option: false, clicks: 1)
        if tool == .lasso {
            for (x, y) in [(35, 5), (35, 25), (25, 25), (25, 35)] {
                e.drag(.init(x, y), shift: false)
            }
        }
        e.up(.init(tool == .lasso ? 5 : 35, 35), shift: false)
    }

    func testShiftMoveStampsOnlyVisitedPositionsAndUndoRestoresTheOriginal() {
        var original = blank
        for x in 15...22 { original[x, 15] = ink }
        for tool in [Tool.select, .lasso] {
            let e = editor(tool, image: original)
            selectMotif(e, tool)
            e.down(.init(15, 15), right: false, option: false, clicks: 1)
            var expected = original
            for x in [55, 95, 135] {
                e.drag(.init(x, 15), shift: true)
                for i in x...x+7 { expected[i, 15] = ink }
                XCTAssertEqual(e.image, expected)
            }
            e.up(.init(135, 15), shift: true)
            XCTAssertEqual(e.past, [original])
            e.clear()
            XCTAssertEqual(e.image.pixels.filter { $0 == ink }.count, 24)
            e.undo()
            XCTAssertEqual(e.image, expected)
            e.undo()
            XCTAssertEqual(e.image, original)
        }
    }

    func testPaperBeforeLiftingAndLiveTransparencyAfterMoving() {
        var original = blank
        original[10, 15] = ink
        for y in 0..<100 { for x in 80..<140 { original[x, y] = red } }
        for tool in [Tool.select, .lasso] {
            let e = editor(tool, image: original)
            selectMotif(e, tool)
            e.background = red
            XCTAssertEqual(e.image, original)
            e.stroke(from: .init(10, 15), to: .init(90, 15))
            XCTAssertEqual(e.image[10, 15], red)
            e.background = white
            XCTAssertEqual(e.image[95, 15], red)
            XCTAssertEqual(e.image[90, 15], ink)
            e.opaque = true
            XCTAssertEqual(e.image[95, 15], white)
            XCTAssertEqual(e.image[110, 30], tool == .lasso ? red : white)
            e.opaque = false
            e.background = ink
            XCTAssertEqual(e.image[95, 15], white)
            XCTAssertEqual(e.image[90, 15], red)
            XCTAssertEqual(e.image[10, 15], red)
            e.undo()
            XCTAssertEqual(e.image, original)
        }
    }

    func testTransparentPasteCanBecomeVisibleAndUndoWithoutAnotherDrag() {
        let original = Bitmap(width: 10, height: 10, color: red)
        let e = editor(.select, image: original)
        e.insert(Bitmap(width: 3, height: 2))
        XCTAssertEqual(e.image, original)
        XCTAssertFalse(e.canUndo)
        e.opaque = true
        XCTAssertEqual(e.image[1, 1], white)
        XCTAssertEqual(e.image[3, 1], red)
        e.undo()
        XCTAssertEqual(e.image, original)
        e.redo()
        XCTAssertEqual(e.image[1, 1], white)
    }

    func testResizePreviewsBoundsAndStretchesTheOriginalOnlyOnRelease() {
        var original = blank
        for x in 31...38 { original[x, 31] = ink }
        let e = editor(.select, image: original)
        e.stroke(from: .init(21, 21), to: .init(51, 51))
        e.beginSelectionResize(at: .init(53, 36), horizontal: 1, vertical: 0)
        e.drag(.init(37, 36), shift: false)
        XCTAssertEqual(e.marquee, CGRect(x: 21, y: 21, width: 16, height: 31))
        XCTAssertEqual(e.image, original)
        e.up(.init(85, 36), shift: false)
        XCTAssertEqual(e.selection?.bounds, CGRect(x: 21, y: 21, width: 64, height: 31))
        var expected = blank
        for x in 42...57 { expected[x, 31] = ink }
        XCTAssertEqual(e.image, expected)
        e.undo()
        XCTAssertEqual(e.image, original)
    }
}

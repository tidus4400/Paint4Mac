import AppKit
import XCTest
@testable import Paint4Mac

final class ZoomGestureTests: XCTestCase {
    func testMouseWheelNeedsCommandAndUsesPhysicalDirection() {
        var input = ZoomGestures()
        func wheel(_ delta: CGFloat, command: Bool = true, inverted: Bool = false) -> Int? {
            input.wheel(delta: delta, command: command, precise: false, inverted: inverted,
                        phase: [], momentum: [])
        }
        XCTAssertNil(wheel(1, command: false))
        XCTAssertEqual(wheel(0), 0)
        XCTAssertEqual(wheel(1), 1)
        XCTAssertEqual(wheel(-1), -1)
        XCTAssertEqual(wheel(-1, inverted: true), 1)
        XCTAssertEqual(wheel(1, inverted: true), -1)
        XCTAssertEqual(wheel(12), 1, "Accelerated mouse events should still move one level")
    }

    func testPreciseWheelAccumulatesAndDoesNotZoomOnMomentum() {
        var input = ZoomGestures()
        func wheel(_ delta: CGFloat, _ phase: NSEvent.Phase = .changed,
                   command: Bool = true, momentum: NSEvent.Phase = []) -> Int? {
            input.wheel(delta: delta, command: command, precise: true, inverted: false,
                        phase: phase, momentum: momentum)
        }
        XCTAssertEqual(wheel(12, .began), 0)
        XCTAssertEqual(wheel(24), 1)
        XCTAssertEqual(wheel(28), 1)
        XCTAssertEqual(wheel(-17), 0)
        XCTAssertEqual(wheel(0, .ended), 0)
        XCTAssertEqual(wheel(-80, [], command: false, momentum: .began), 0)
        XCTAssertEqual(wheel(-80, [], command: false, momentum: .ended), 0)
        XCTAssertEqual(wheel(-16, .began), 0)
        XCTAssertEqual(wheel(-16), -1)
        XCTAssertNil(wheel(80, .began, command: false))
        XCTAssertNil(wheel(80, [], command: false, momentum: .changed))
    }

    func testPinchAccumulatesWithoutCarryingOverBetweenGestures() {
        var input = ZoomGestures()
        XCTAssertEqual(input.pinch(0.10, phase: .began), 0)
        XCTAssertEqual(input.pinch(0.10, phase: .changed), 1)
        XCTAssertEqual(input.pinch(0.15, phase: .changed), 0)
        XCTAssertEqual(input.pinch(-0.2, phase: .changed), -1)
        XCTAssertEqual(input.pinch(-0.5, phase: .cancelled), 0)
        XCTAssertEqual(input.pinch(-0.15, phase: .began), 0)
        XCTAssertEqual(input.pinch(0, phase: .ended), 0)
        XCTAssertEqual(input.pinch(-0.10, phase: .began), 0)
        XCTAssertEqual(input.pinch(-0.10, phase: .changed), -1)
        XCTAssertEqual(input.pinch(0.40, phase: .changed), 2)
    }

    func testLargePinchesClampAndPreserveEditsSelectionAndHistory() {
        var input = ZoomGestures()
        let editor = Editor()
        editor.click(4, 5)
        editor.selectAll()
        let original = editor.image
        let revision = editor.revision
        let selection = editor.selection?.bounds
        let history = editor.past.count
        editor.zoom = 6
        editor.changeZoom(input.pinch(1.2, phase: .began))
        XCTAssertEqual(editor.zoom, 8)
        editor.changeZoom(input.pinch(-0.2, phase: .changed))
        XCTAssertEqual(editor.zoom, 6)
        editor.changeZoom(input.pinch(-0.9, phase: .changed))
        XCTAssertEqual(editor.zoom, 1)
        XCTAssertNil(editor.zoomAnchor)
        XCTAssertEqual(editor.image, original)
        XCTAssertEqual(editor.revision, revision)
        XCTAssertNotNil(selection)
        XCTAssertEqual(editor.selection?.bounds, selection)
        XCTAssertEqual(editor.past.count, history)
        XCTAssertTrue(editor.dirty)
    }
}

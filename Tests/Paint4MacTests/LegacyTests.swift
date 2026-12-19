import PaintCore
import XCTest
@testable import Paint4Mac

final class LegacyTests: XCTestCase {
    @MainActor func testToolSymbolsFitMeasuredBoundsAndUseOnlySolidColors() async {
        // Margins within the 16-point tile, before the button's four-point inset.
        let symbols: [(tool: Tool, x: Int, y: Int, width: Int, height: Int)] = [
            (.lasso, 0, 0, 16, 16),     (.select, 0, 2, 15, 11),
            (.eraser, 1, 2, 14, 11),    (.bucket, 0, 1, 16, 14),
            (.sample, 0, 0, 16, 15),    (.zoom, 0, 0, 15, 16),
            (.pencil, 3, 0, 9, 15),     (.brush, 3, 0, 9, 16),
            (.spray, 0, 1, 16, 13),     (.text, 1, 2, 14, 12),
            (.line, 1, 1, 14, 13),      (.curve, 5, 0, 6, 15),
            (.rectangle, 0, 2, 15, 11), (.polygon, 1, 1, 14, 13),
            (.ellipse, 0, 3, 15, 10),   (.rounded, 0, 2, 15, 11)
        ]
        let colors: Set<UInt32> = [0, 0xff000000, 0xffffffff, 0xffc0c0c0, 0xff808080, 0xff000080,
                                   0xff008080, 0xff800000, 0xff808000, 0xff0000ff, 0xffffff00]
        XCTAssertEqual(symbols.map(\.tool), Tool.allCases)
        for symbol in symbols {
            let image = LegacyToolIcon.bitmap(for: symbol.tool)
            let name = symbol.tool.rawValue
            XCTAssertEqual([image.width, image.height], [16, 16], name)
            XCTAssertTrue(Set(image.pixels).isSubset(of: colors), name)
            var bounds = CGRect.null
            for y in 0..<16 {
                for x in 0..<16 where image[x, y] != 0 {
                    bounds = bounds.union(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
            XCTAssertEqual(bounds, CGRect(x: symbol.x, y: symbol.y, width: symbol.width, height: symbol.height), name)
        }
    }

    func testMeasuredOptionsUseTheSameEditorSettingsInBothModes() {
        let e = Editor()
        XCTAssertFalse(e.legacyMode)
        e.brush = 24
        e.legacyMode = true
        XCTAssertEqual(e.brush, 24)
        XCTAssertEqual(LegacyToolOption.choices(for: .brush).map(\.count), [3, 3, 3, 3])
        XCTAssertEqual(LegacyToolOption.choices(for: .zoom).flatMap { $0 }, [.scale(1), .scale(2), .scale(6), .scale(8)])
        XCTAssertEqual(LegacyToolOption.choices(for: .eraser).flatMap { $0 }, [.eraser(4), .eraser(6), .eraser(8), .eraser(10)])
        XCTAssertEqual(LegacyToolOption.choices(for: .line), LegacyToolOption.choices(for: .curve))
        for tool in Tool.allCases {
            for option in LegacyToolOption.choices(for: tool).joined() {
                if tool == .zoom { e.choose(.brush) }
                e.choose(tool)
                option.apply(to: e)
                XCTAssertTrue(option.isSelected(in: e), option.label)
                if tool == .zoom { XCTAssertEqual(e.tool, .brush) }
            }
        }
        e.legacyMode = false
        XCTAssertEqual(e.stroke, 5)
        XCTAssertEqual(e.eraser, 10)
        XCTAssertEqual(e.brush, 2)
        XCTAssertEqual(e.radius, 12)
        XCTAssertEqual(e.fill, .solid)
        XCTAssertFalse(e.opaque)
        XCTAssertTrue(e.past.isEmpty)
        XCTAssertFalse(e.dirty)
    }

    func testAttributesDefaultPreservesUnitsAndOnlyChangesTheDraft() {
        let e = Editor()
        e.reset(Bitmap(width: 11, height: 7))
        var draft = DialogDraft(editor: e, dialog: .attributes)
        draft.changeUnit(to: .inches)
        draft.monochrome = true
        draft.restoreDefaultDimensions()
        XCTAssertEqual(draft.unit, .inches)
        XCTAssertTrue(draft.monochrome)
        guard case .attributes(640, 480) = draft.validate(in: e) else { return XCTFail("Default dimensions") }
        XCTAssertEqual(e.image.width, 11)
        XCTAssertFalse(e.monochrome)
    }

    func testCustomZoomAndRotationApplyOnlyTheChosenAction() {
        let e = Editor()
        var image = Bitmap(width: 8, height: 6)
        image[1, 2] = 0xff0000ff
        e.reset(image)
        e.sheet = .choice(.zoom(1))
        LegacyChoiceDraft.zoom(7).apply(to: e)
        XCTAssertEqual(e.zoom, 1)
        LegacyChoiceDraft.zoom(6).apply(to: e)
        XCTAssertEqual(e.zoom, 6)
        XCTAssertTrue(e.canPresent && !e.canUndo)
        e.sheet = .choice(.horizontal)
        LegacyChoiceDraft.rotate(1).apply(to: e)
        XCTAssertEqual(e.image, image.rotated(quarterTurns: 1))
        e.undo()
        XCTAssertEqual(e.image, image)
        XCTAssertEqual(e.zoom, 6)
    }

    func testUnderliningChangesTextOnlyOnCommitAndUndoesAsOneEdit() {
        let e = Editor()
        let blank = Bitmap(width: 100, height: 50)
        e.reset(blank)
        e.legacyMode = true
        e.choose(.text)
        for underline in [false, true] {
            e.stroke(from: .init(2, 2), to: .init(96, 40))
            e.textDraft?.text = "Test"
            e.textDraft?.size = "20"
            e.textDraft?.underline = underline
            XCTAssertEqual(e.image, blank)
            let previous = e.future.first
            XCTAssertTrue(e.commitText())
            if underline { XCTAssertNotEqual(e.image, previous) }
            XCTAssertNotEqual(e.image, blank)
            e.undo()
            XCTAssertEqual(e.image, blank)
        }
    }
}

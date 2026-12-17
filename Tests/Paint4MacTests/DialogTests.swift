import AppKit
import PaintCore
import XCTest
@testable import Paint4Mac

final class DialogTests: XCTestCase {
    func testSwiftUISwatchColorsRoundTripInSRGB() {
        let editor = Editor()
        let samples = editor.swatches + (0...255).map { 0xff000000 | UInt32($0) * 0x010101 }
        for value in samples { XCTAssertEqual(UInt32(rgb: value.color), value) }
    }

    private let white: UInt32 = 0xFFFFFFFF
    private let black: UInt32 = 0xFF000000
    private let red: UInt32 = 0xFFFF0000
    private let green: UInt32 = 0xFF00FF00

    private func editor(_ dialog: Dialog, width: Int = 3, height: Int = 2) -> Editor {
        let editor = Editor()
        editor.reset(Bitmap(width: width, height: height))
        editor.dialog = dialog
        return editor
    }

    private func assertRejected(_ draft: DialogDraft, by editor: Editor, silent: Bool = false,
                                file: StaticString = #filePath, line: UInt = #line) {
        let revision = editor.revision, palette = editor.palette, ink = editor.foreground
        let input = draft.validate(in: editor)
        XCTAssertFalse(input.canApply, file: file, line: line)
        XCTAssertEqual(input.problem == nil, silent, file: file, line: line)
        draft.apply(to: editor)
        XCTAssertEqual(editor.dialog, draft.dialog, file: file, line: line)
        XCTAssertEqual(editor.revision, revision, file: file, line: line)
        XCTAssertEqual(editor.palette, palette, file: file, line: line)
        XCTAssertEqual(editor.foreground, ink, file: file, line: line)
        XCTAssertTrue(editor.past.isEmpty, file: file, line: line)
    }

    func testCanvasUnitsRoundTripEveryLegalSideLength() {
        XCTAssertEqual(CanvasUnit.allCases.map(\.symbol), ["px", "in", "cm"])
        for unit in CanvasUnit.allCases {
            for pixels in 1...32768 {
                let text = unit.display(pixels)
                guard unit.pixels(from: text) == pixels else {
                    return XCTFail("\(pixels) px did not survive conversion to \(text) \(unit.symbol)")
                }
            }
        }
    }

    func testAttributesSwitchUnitsWithoutDriftAndAcceptDecimalComma() {
        let e = editor(.attributes, width: 301, height: 179)
        e.zoom = 8
        var draft = DialogDraft(editor: e, dialog: .attributes)
        for _ in 0..<4 {
            draft.changeUnit(to: .inches)
            draft.changeUnit(to: .centimeters)
            draft.changeUnit(to: .pixels)
        }
        XCTAssertEqual(draft.width, "301")
        XCTAssertEqual(draft.height, "179")
        draft.changeUnit(to: .inches)
        draft.width = "1.5"
        draft.height = "0,25"
        draft.changeUnit(to: .centimeters)
        XCTAssertEqual(Double(draft.width), 3.81)
        XCTAssertEqual(Double(draft.height), 0.635)
        draft.width = "2,54"
        draft.height = "1.27"
        XCTAssertFalse(e.dirty)
        draft.apply(to: e)
        XCTAssertEqual(e.image.width, 96)
        XCTAssertEqual(e.image.height, 48)
        XCTAssertNil(e.dialog)
    }

    func testInvalidDimensionsAndAreasCannotApplyOrChangeUnits() {
        let e = editor(.attributes)
        var draft = DialogDraft(editor: e, dialog: .attributes)
        draft.monochrome = true
        for (width, height) in [("", "1"), ("1", "-1"), ("0", "1"), ("2.5", "3"), ("32769", "1"),
                                ("32768", "1025"), ("32768", String(Int.max))] {
            draft.width = width
            draft.height = height
            draft.changeUnit(to: .inches)
            XCTAssertEqual(draft.unit, .pixels)
            assertRejected(draft, by: e)
        }
        draft.width = "32768"
        draft.height = "1024"
        XCTAssertTrue(draft.validate(in: e).canApply)
        draft.changeUnit(to: .centimeters)
        for invalid in ["", "abc", "nan", "-inf", "1e308", "0.001", "-2", "9999999"] {
            draft.width = invalid
            assertRejected(draft, by: e)
        }
        XCTAssertFalse(e.monochrome)
    }

    func testAttributesCropPadAndSwitchModeInOneUndoStep() {
        let e = editor(.attributes)
        var original = e.image
        original.pixels = [red, green, white, black, white, green]
        e.reset(original)
        e.background = red
        e.selectAll()
        var draft = DialogDraft(editor: e, dialog: .attributes)
        draft.width = "2"
        draft.height = "3"
        draft.monochrome = true
        XCTAssertEqual(e.image, original)
        XCTAssertFalse(e.monochrome)
        draft.apply(to: e)
        XCTAssertNil(e.dialog)
        XCTAssertNil(e.selection)
        XCTAssertEqual(e.image.pixels, [black, white, black, white, black, black])
        XCTAssertTrue(e.monochrome)
        XCTAssertEqual(e.past.count, 1)
        XCTAssertTrue(DialogDraft(editor: e, dialog: .attributes).monochrome)
        e.undo()
        XCTAssertEqual(e.image, original)
        XCTAssertFalse(e.monochrome)
        XCTAssertFalse(e.dirty)
        e.redo()
        XCTAssertTrue(e.monochrome)
        XCTAssertEqual(e.image.width, 2)
        e.dialog = .attributes
        var color = DialogDraft(editor: e, dialog: .attributes)
        color.monochrome = false
        color.apply(to: e)
        XCTAssertFalse(e.monochrome)
        XCTAssertEqual(e.image.pixels, [black, white, black, white, black, black])
    }

    func testUnchangedAttributesPreserveSelectionAndHistory() {
        let e = editor(.attributes)
        e.selectAll()
        DialogDraft(editor: e, dialog: .attributes).apply(to: e)
        XCTAssertNil(e.dialog)
        XCTAssertNotNil(e.selection)
        XCTAssertTrue(e.past.isEmpty)
        XCTAssertFalse(e.dirty)
    }

    func testStretchAndSkewLimitsValidateBeforeAllocating() {
        let e = editor(.transform)
        var draft = DialogDraft(editor: e, dialog: .transform)
        for bad in ["-1", "0", "501", "1.25", "", String(Int.max)] {
            draft.horizontal = bad
            assertRejected(draft, by: e)
            draft.horizontal = "100"
            draft.vertical = bad
            assertRejected(draft, by: e)
            draft.vertical = "100"
        }
        for bad in ["-1", "90", "5.5", "x", ""] {
            draft.degrees = bad
            assertRejected(draft, by: e)
        }
        draft.horizontal = "500"
        draft.vertical = "1"
        draft.degrees = "89"
        XCTAssertTrue(draft.validate(in: e).canApply)
        e.reset(Bitmap(width: 8000, height: 1))
        assertRejected(draft, by: e)
        draft.horizontal = "100"
        draft.vertical = "100"
        e.reset(Bitmap(width: 1, height: 600))
        assertRejected(draft, by: e)
    }

    func testStretchRoundsNearestAndKeepsAtLeastOnePixel() {
        let e = editor(.transform, width: 3, height: 5)
        e.image[0, 2] = red
        e.image[2, 2] = green
        var draft = DialogDraft(editor: e, dialog: .transform)
        draft.horizontal = "50"
        draft.vertical = "1"
        guard case .transform(let plan) = draft.validate(in: e) else { return XCTFail("Expected valid sizes") }
        XCTAssertEqual(plan.width, 2)
        XCTAssertEqual(plan.height, 1)
        draft.apply(to: e)
        XCTAssertEqual(e.image.pixels, [red, green])
        XCTAssertEqual(e.past.count, 1)
        XCTAssertNil(e.dialog)
    }

    func testSkewPreviewMatchesImageOnEachAxisAndUsesBackground() {
        for across in [true, false] {
            let e = editor(.transform)
            e.background = green
            e.image[0, 0] = red
            var draft = DialogDraft(editor: e, dialog: .transform)
            draft.horizontal = "200"
            draft.degrees = "45"
            draft.skewAcross = across
            guard case .transform(let plan) = draft.validate(in: e) else { return XCTFail("Invalid skew") }
            XCTAssertEqual(plan.outputWidth, across ? 8 : 6)
            XCTAssertEqual(plan.outputHeight, across ? 2 : 8)
            draft.apply(to: e)
            XCTAssertEqual(e.image.width, plan.outputWidth)
            XCTAssertEqual(e.image.height, plan.outputHeight)
            XCTAssertEqual(e.image[0, 0], green)
            XCTAssertEqual(e.image[across ? 2 : 0, across ? 0 : 6], red)
            XCTAssertEqual(e.past.count, 1)
        }
    }

    func testSkewSelectionUsesSelectionSizeAndKeepsUnderlayVisible() throws {
        let e = editor(.transform, width: 10, height: 10)
        let underlay = Bitmap(width: 10, height: 10, color: green)
        e.selection = Selection(content: Bitmap(width: 2, height: 2, color: red),
                                origin: .init(1, 1), underlay: underlay)
        e.opaque = true
        e.renderSelection()
        let before = e.image
        var draft = DialogDraft(editor: e, dialog: .transform)
        draft.degrees = "45"
        draft.apply(to: e)
        let selection = try XCTUnwrap(e.selection)
        XCTAssertEqual(selection.origin, .init(1, 1))
        XCTAssertEqual(selection.content.width, 4)
        XCTAssertEqual(selection.content.height, 2)
        XCTAssertEqual(selection.content[0, 0], 0)
        XCTAssertEqual(e.image[1, 1], green)
        XCTAssertEqual(e.image[3, 1], red)
        e.undo()
        XCTAssertEqual(e.image, before)
    }

    func testTextEmptySizeAndUTF16Bounds() {
        let e = editor(.text)
        var draft = DialogDraft(editor: e, dialog: .text)
        assertRejected(draft, by: e, silent: true)
        draft.text = String(repeating: "🎨", count: 2048)
        for size in ["1", "512"] {
            draft.size = size
            XCTAssertTrue(draft.validate(in: e).canApply)
            XCTAssertNil(draft.validate(in: e).problem)
        }
        draft.text += "a"
        assertRejected(draft, by: e)
        draft.text = "A"
        for size in ["0", "513", "8.5", "", "abc", String(Int.max)] {
            draft.size = size
            assertRejected(draft, by: e)
        }
    }

    func testTextCommitsOnceWithAvailableAndMissingFonts() {
        for family in ["Helvetica", "UnknownFontForDialogTest"] {
            let e = editor(.text, width: 96, height: 64)
            e.foreground = black
            var draft = DialogDraft(editor: e, dialog: .text)
            draft.family = family
            draft.text = "Hello\nWorld"
            draft.bold = true
            draft.italic = true
            draft.apply(to: e)
            XCTAssertNil(e.dialog)
            XCTAssertTrue(e.dirty)
            XCTAssertEqual(e.past.count, 1)
            e.undo()
            XCTAssertFalse(e.dirty)
        }
    }

    func testSwatchOnlyUpdatesSelectedEntryAndForegroundOnApply() {
        let e = editor(.swatch)
        e.colorIndex = 5
        var expected = e.palette
        var draft = DialogDraft(editor: e, dialog: .swatch)
        XCTAssertEqual(UInt32(rgb: draft.swatch), expected[5])
        draft.swatch = green.color
        XCTAssertEqual(e.palette, expected)
        draft.apply(to: e)
        expected[5] = green
        XCTAssertEqual(e.palette, expected)
        XCTAssertEqual(e.foreground, green)
        XCTAssertEqual(e.background, white)
        XCTAssertNil(e.dialog)
        XCTAssertTrue(e.past.isEmpty)
        XCTAssertFalse(e.dirty)
    }

    func testSwatchCannotChangeFixedBlackAndWhitePatterns() {
        let e = editor(.swatch)
        var draft = DialogDraft(editor: e, dialog: .swatch)
        draft.swatch = green.color
        e.reset(e.image, depth: .monochrome)
        let patterns = e.swatches
        assertRejected(draft, by: e)
        XCTAssertEqual(e.swatches, patterns)
    }

    func testSwatchInvalidIndexFallsBackToForegroundAndBlocksApply() {
        let e = editor(.swatch)
        e.foreground = red
        for index in [-1, e.palette.count] {
            e.colorIndex = index
            var draft = DialogDraft(editor: e, dialog: .swatch)
            XCTAssertEqual(UInt32(rgb: draft.swatch), red)
            draft.swatch = green.color
            assertRejected(draft, by: e)
        }
    }
}

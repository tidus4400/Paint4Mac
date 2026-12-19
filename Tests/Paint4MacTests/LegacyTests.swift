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

    func testLegacyCanvasPointerBoundsHotspotsAndContrast() throws {
        let crosses: [Tool] = [.lasso, .select, .text, .line, .curve, .rectangle, .polygon, .ellipse, .rounded]
        let groups: [([Tool], Int, Int, Int, Int)] = [
            (crosses, 21, 21, 10, 10), ([.brush], 19, 19, 9, 9), ([.pencil], 11, 17, 0, 16),
            ([.sample], 16, 16, 0, 15), ([.bucket], 17, 15, 2, 14), ([.spray], 17, 13, 0, 12),
            ([.zoom], 17, 18, 2, 2), ([.eraser], 1, 1, 0, 0)
        ]
        XCTAssertEqual(Set(groups.flatMap { $0.0 }), Set(Tool.allCases))
        let cross = LegacyCursor.drawing(for: .line)
        let e = Editor()
        e.legacyMode = true
        for (tools, width, height, x, y) in groups {
            for tool in tools {
                let cursor = LegacyCursor.drawing(for: tool)
                let image = cursor.bitmap, name = tool.rawValue
                XCTAssertEqual([image.width, image.height], [width, height], name)
                XCTAssertEqual(cursor.hotSpot, CGPoint(x: x, y: y), name)
                if tool == .eraser {
                    XCTAssertEqual(image.pixels, [0])
                    XCTAssertTrue(cursor.inverse.isEmpty)
                    continue
                }
                XCTAssertEqual(Set(image.pixels), [0, 0xff000000, 0xffffffff], name)
                let bounds = CGRect(x: 0, y: 0, width: width, height: height)
                var visible = CGRect.null
                for i in image.pixels.indices where image.pixels[i] != 0 {
                    visible = visible.union(CGRect(x: i % width, y: i / width, width: 1, height: 1))
                }
                for point in cursor.inverse {
                    XCTAssertEqual(image[point.x, point.y], 0, name)
                    visible = visible.union(CGRect(x: point.x, y: point.y, width: 1, height: 1))
                }
                XCTAssertEqual(visible, bounds, name)
                if !cursor.inverse.isEmpty {
                    e.choose(tool)
                    let mark = try XCTUnwrap(LegacyCursorPreview.Mark(e))
                    XCTAssertEqual(mark, .contrast(tool))
                    // The contrast overlay tracks the pointer, even between drawing pixels.
                    let frame = mark.frame(at: PixelPoint(2, 3), zoom: 8, viewport: .zero, bounds: .zero,
                                           pointer: CGPoint(x: 19.8, y: 29.5))
                    XCTAssertEqual(frame, CGRect(x: 19 - x, y: 29 - y, width: width, height: height), name)
                }
                if crosses.contains(tool) {
                    XCTAssertEqual(image, cross.bitmap, name)
                    XCTAssertEqual(cursor.inverse, [PixelPoint(10, 10)], name)
                } else if tool == .bucket || tool == .spray {
                    XCTAssertGreaterThan(cursor.inverse.count, 1, name)
                    XCTAssertTrue(cursor.inverse.contains(PixelPoint(x, y)), name)
                } else {
                    XCTAssertTrue(cursor.inverse.isEmpty, name)
                }
            }
        }
        let arms = LegacyCursor.drawing(for: .brush).bitmap
        for y in 5...13 { for x in 5...13 { XCTAssertEqual(arms[x, y], 0) } }
    }

    func testLegacyBrushAndEraserPreviewFollowTheDrawingGrid() throws {
        typealias Mark = LegacyCursorPreview.Mark
        let e = Editor()
        e.choose(.brush)
        XCTAssertNil(Mark(e))
        e.legacyMode = true
        e.foreground = 0xffff0000
        e.background = 0xff00ff00
        let pixel = PixelPoint(12, 21)
        for tool in [Tool.brush, .eraser] {
            e.choose(tool)
            for size in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 16, 24, 32] {
                e.activeSize = size
                for zoom in Editor.scales {
                    e.zoom = zoom
                    let mark = try XCTUnwrap(Mark(e))
                    let expected: Mark = tool == .brush ? .brush(e.brushTip, size, e.foreground)
                                                        : .eraser(size, e.background)
                    XCTAssertEqual(mark, expected)
                    let frame = mark.frame(at: pixel, zoom: zoom, viewport: .zero, bounds: .zero)
                    XCTAssertEqual(frame.size, CGSize(width: size * zoom, height: size * zoom))
                    // Even widths straddle the upper-left corner of the target pixel.
                    let offset: CGFloat = size.isMultiple(of: 2) ? 0 : 0.5
                    XCTAssertEqual(frame.midX, (12 + offset) * CGFloat(zoom))
                    XCTAssertEqual(frame.midY, (21 + offset) * CGFloat(zoom))
                }
            }
        }
        e.choose(.brush)
        e.brushTip = .slash
        e.down(pixel, right: true, option: false, clicks: 1)
        XCTAssertEqual(Mark(e), .brush(.slash, 32, e.background))
        e.cancel()
        XCTAssertEqual(Mark(e), .brush(.slash, 32, e.foreground))
        XCTAssertFalse(e.dirty)
    }

    func testLegacyMagnifierRoundsAndClampsTheNextViewportOnlyAtActualSize() throws {
        let e = Editor()
        e.legacyMode = true
        e.choose(.zoom)
        e.useMagnifier(8)
        e.choose(.zoom)
        for zoom in Editor.scales where zoom > 1 {
            e.zoom = zoom
            XCTAssertNil(LegacyCursorPreview.Mark(e))
        }
        e.zoom = 1
        let mark = try XCTUnwrap(LegacyCursorPreview.Mark(e))
        XCTAssertEqual(mark, .magnifier(8))
        let viewport = CGRect(x: 0, y: 0, width: 551, height: 311)
        let bounds = CGRect(x: 0, y: 0, width: 640, height: 480)
        func frame(_ x: Int, _ y: Int) -> CGRect {
            mark.frame(at: PixelPoint(x, y), zoom: 1, viewport: viewport, bounds: bounds)
        }
        XCTAssertEqual(frame(100, 100), CGRect(x: 66, y: 81, width: 69, height: 39))
        XCTAssertEqual(frame(0, 0), CGRect(x: 0, y: 0, width: 69, height: 39))
        XCTAssertEqual(frame(639, 479), CGRect(x: 571, y: 441, width: 69, height: 39))
        let tiny = CGRect(x: 0, y: 0, width: 5, height: 3)
        XCTAssertEqual(mark.frame(at: PixelPoint(4, 2), zoom: 1, viewport: viewport, bounds: tiny), tiny)
    }
}

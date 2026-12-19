import SwiftUI
import XCTest
import PaintCore
@testable import Paint4Mac

/// Run in a macOS graphical session. Windows stay offscreen, and the events
/// below go directly to the view under test, never to the system event queue.
final class ViewTests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        try XCTSkipUnless(ProcessInfo.processInfo.environment["PAINT4MAC_UI_TESTS"] == "1",
                          "Set PAINT4MAC_UI_TESTS=1 in a macOS test session.")
    }

    @MainActor private func window(for view: NSView) -> NSWindow {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: view.bounds, styleMask: [.titled, .closable],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        view.layoutSubtreeIfNeeded()
        return window
    }

    @MainActor private func findPaper(in view: NSView) -> Paper? {
        if let paper = view as? Paper { return paper }
        for child in view.subviews {
            if let paper = findPaper(in: child) { return paper }
        }
        return nil
    }

    @MainActor func testWorkspaceHostsZoomedCanvasAndEveryTool() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        editor.reset(Bitmap(width: 256, height: 128))
        editor.zoom = 4
        editor.grid = true
        editor.thumbnailVisible = true
        editor.zoomAnchor = PixelPoint(160, 96)
        editor.cursor = PixelPoint(12, 8)
        editor.marquee = CGRect(x: 2, y: 3, width: 10, height: 20)
        let host = NSHostingView(rootView: Workspace(editor: editor))
        host.setFrameSize(NSSize(width: 920, height: 655))
        let window = window(for: host)
        defer { window.close() }
        XCTAssertFalse(window.isVisible)
        let paper = try XCTUnwrap(findPaper(in: host))
        XCTAssertTrue(paper.editor === editor)
        XCTAssertTrue(paper.enclosingScrollView?.documentView === paper)
        XCTAssertEqual(paper.frame.size, NSSize(width: 1024, height: 512))
        XCTAssertNil(editor.zoomAnchor)
        XCTAssertNotNil(editor.requestFocus)

        XCTAssertEqual(Tool.allCases.count, 16)
        for tool in Tool.allCases {
            // Assign directly so a tool change cannot bring the test window forward.
            editor.tool = tool
            host.rootView = Workspace(editor: editor)
            host.layoutSubtreeIfNeeded()
            XCTAssertGreaterThanOrEqual(host.fittingSize.width, 790, tool.rawValue)
            let icon = NSHostingView(rootView: ToolIcon(tool: tool))
            XCTAssertEqual(icon.fittingSize, NSSize(width: 22, height: 22), tool.rawValue)
        }

        editor.toolboxVisible = false
        editor.colorsVisible = false
        editor.statusVisible = false
        editor.thumbnailVisible = false
        editor.zoom = 1
        host.rootView = Workspace(editor: editor)
        host.layoutSubtreeIfNeeded()
        let compact = try XCTUnwrap(findPaper(in: host))
        XCTAssertEqual(compact.frame.size, NSSize(width: 256, height: 128))
        XCTAssertFalse(window.isVisible)
    }

    @MainActor func testLegacyModeSwitchKeepsOneDocumentAndRestoresWindowChrome() async throws {
        _ = NSApplication.shared
        let suite = "Paint4MacTests." + UUID().uuidString
        let preferences = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { preferences.removePersistentDomain(forName: suite) }
        let delegate = AppDelegate(preferences: preferences)
        let editor = delegate.editor
        let window = delegate.window
        defer { window.delegate = nil; window.close() }
        let host = try XCTUnwrap(window.contentView)
        host.layoutSubtreeIfNeeded()
        let paper = try XCTUnwrap(findPaper(in: host))
        editor.requestFocus = nil
        editor.click(15, 17)
        editor.selectAll()
        editor.zoom = 4
        let selected = editor.selection?.bounds, pixels = editor.image
        let menu = PaintMenu.legacyBar(for: editor)
        XCTAssertEqual(menu.items.map(\.title), ["File", "Edit", "View", "Image", "Options", "Help"])
        let view = try XCTUnwrap(menu.item(withTitle: "View")?.submenu)
        let toggle = try XCTUnwrap(view.item(withTitle: "Legacy Mode"))
        view.update()
        XCTAssertTrue(toggle.isEnabled)
        for enabled in [true, false] {
            view.performActionForItem(at: view.index(of: toggle))
            processEvents(for: 0.1)
            host.layoutSubtreeIfNeeded()
            view.update()
            XCTAssertEqual(toggle.state, enabled ? .on : .off)
            XCTAssertEqual(editor.legacyMode, enabled)
            XCTAssertEqual(AppDelegate(preferences: preferences).editor.legacyMode, enabled)
            XCTAssertEqual(window.styleMask.contains(.titled), !enabled)
            XCTAssertTrue(window.styleMask.contains(.resizable))
            XCTAssertTrue(window.acceptsMouseMovedEvents)
            XCTAssertTrue(window.contentView === host)
            XCTAssertTrue(findPaper(in: host) === paper)
            XCTAssertEqual(paper.superview is LegacyPaperFrame, enabled)
            XCTAssertEqual(paper.enclosingScrollView?.verticalScroller is LegacyScroller, enabled)
            XCTAssertTrue(editor.dirty && editor.canUndo && !editor.canRedo)
            XCTAssertEqual(editor.selection?.bounds, selected)
            XCTAssertEqual(editor.image, pixels)
            XCTAssertEqual(editor.zoom, 4)
            XCTAssertFalse(window.isVisible)
        }
        editor.undo()
        XCTAssertFalse(editor.dirty)
        editor.redo()
        XCTAssertEqual(editor.image, pixels)
        editor.dialog = .attributes
        view.update()
        XCTAssertFalse(toggle.isEnabled)
    }

    @MainActor func testLegacyWorkspaceGeometryOptionsAndPalette() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        editor.legacyMode = true
        let host = NSHostingView(rootView: Workspace(editor: editor))
        host.setFrameSize(NSSize(width: 640, height: 452))
        let window = window(for: host)
        defer { window.close() }
        let paper = try XCTUnwrap(findPaper(in: host))
        let top = host.convert(.zero as NSPoint, from: paper)
        XCTAssertEqual(top.x, 66, accuracy: 1)
        XCTAssertEqual(host.isFlipped ? top.y : host.bounds.height - top.y, 47, accuracy: 1)
        for tool in Tool.allCases {
            editor.tool = tool
            host.rootView = Workspace(editor: editor)
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(NSHostingView(rootView: LegacyToolIcon(tool: tool)).fittingSize,
                           NSSize(width: 16, height: 16))
            XCTAssertEqual(paper.frame.size, NSSize(width: 640, height: 480))
        }
        let swatch = SwatchInput(editor: editor, index: 16)
        swatch.pick(right: true, count: 1)
        XCTAssertEqual(editor.background, 0xffff0000)
        swatch.pick(right: false, count: 1)
        XCTAssertEqual(editor.foreground, 0xffff0000)
        swatch.pick(right: false, count: 2)
        XCTAssertEqual(editor.dialog, .swatch)
        XCTAssertEqual(editor.colorIndex, 16)
        editor.dialog = nil
        for dialog in [Dialog.text, .attributes, .swatch, .transform] {
            let sheet = NSHostingView(rootView: EditorDialog(editor: editor, dialog: dialog))
            XCTAssertGreaterThan(sheet.fittingSize.height, 80)
            XCTAssertLessThanOrEqual(sheet.fittingSize.width, 460)
        }
        XCTAssertEqual(NSHostingView(rootView: PasteSizeDialog(editor: editor)).fittingSize.width, 346)
        for choice in [LegacyChoiceDraft.zoom(1), .horizontal] {
            XCTAssertEqual(NSHostingView(rootView: LegacyChoiceDialog(editor: editor, draft: choice)).fittingSize.width, 260)
        }
        XCTAssertFalse(editor.dirty)
        XCTAssertFalse(window.isVisible)
    }

    @MainActor func testLegacyToolIconsReplicatePixelsAtIntegerScales() async throws {
        _ = NSApplication.shared
        let tools = Tool.allCases
        for scale in [1, 2, 4] {
            for (index, tool) in tools.enumerated() {
                let editor = Editor()
                editor.legacyMode = true
                editor.choose(tool)
                // Center the scale transform on whole points, independent of display density.
                let host = NSHostingView(rootView: LegacyToolbox(editor: editor)
                    .frame(width: 56, height: 270).scaleEffect(CGFloat(scale))
                    .frame(width: 56 * CGFloat(scale), height: 270 * CGFloat(scale)))
                host.setFrameSize(host.fittingSize)
                let window = window(for: host)
                defer { window.close() }
                let factor = scale * Int(window.backingScaleFactor)
                let rep = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 56 * factor,
                    pixelsHigh: 270 * factor, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
                rep.size = host.bounds.size
                host.cacheDisplay(in: host.bounds, to: rep)
                let grid = try XCTUnwrap(Bitmap(cg: try XCTUnwrap(rep.cgImage)))

                func checkButton(_ i: Int, selected: Bool) {
                    let glyph = LegacyToolIcon.bitmap(for: tools[i])
                    let inset = selected ? 5 : 4
                    let left = 4 + 25 * (i % 2), top = 25 * (i / 2)
                    for y in 0..<25 {
                        for x in 0..<25 {
                            let u = (left + x) * factor, v = (top + y) * factor
                            let pixel = grid[u, v]
                            // Composite our drawing over the silver face or the selection checker.
                            if (2...22).contains(x) && (2...22).contains(y) {
                                let paper: UInt32 = selected && (x + y).isMultiple(of: 2) ? 0xffffffff : 0xffc0c0c0
                                let ink = glyph[x - inset, y - inset]
                                if pixel != (ink == 0 ? paper : ink) {
                                    XCTFail("\(tools[i].rawValue) at \(x), \(y) at \(scale)×, selected \(selected)")
                                    return
                                }
                            }
                            for dy in 0..<factor {
                                for dx in 0..<factor where grid[u + dx, v + dy] != pixel {
                                    XCTFail("\(tools[i].rawValue) has a blended pixel at \(x), \(y) at \(scale)×")
                                    return
                                }
                            }
                        }
                    }
                }
                checkButton(index, selected: true)
                checkButton((index + 1) % tools.count, selected: false)
            }
        }
    }

    @MainActor func testLegacyPointerTipsAndRetinaImages() async throws {
        _ = NSApplication.shared
        let previous = NSCursor.current
        let editor = Editor()
        let original = Bitmap(width: 96, height: 80)
        editor.reset(original)
        let paper = Paper(editor)
        let window = window(for: paper)
        defer { window.close(); previous.set() }
        for zoom in Editor.scales {
            editor.zoom = zoom
            // Paper is the window's content view. Resize the window with it so
            // the flipped test coordinate stays inside the visible canvas.
            window.setContentSize(NSSize(width: original.width * zoom, height: original.height * zoom))
            paper.layoutSubtreeIfNeeded()
            let point = NSPoint(x: 8 * zoom + zoom - 1, y: 7 * zoom + zoom / 2)
            XCTAssertTrue(paper.visibleRect.contains(point), "Pointer outside the canvas at \(zoom)×")
            let event = try mouseEvent(in: paper, .mouseMoved, point)
            for tool in Tool.allCases {
                editor.choose(tool)
                editor.legacyMode = true
                paper.refresh()
                paper.cursorUpdate(with: event)
                paper.mouseMoved(with: event)
                let cursor = NSCursor.current, glyph = LegacyCursor.drawing(for: tool)
                let icon = glyph.bitmap
                XCTAssertEqual(editor.cursor, PixelPoint(8, 7))
                XCTAssertEqual(cursor.hotSpot, glyph.hotSpot, tool.rawValue)
                XCTAssertEqual(cursor.image.size, NSSize(width: icon.width, height: icon.height))
                // AppKit sometimes reports the backing width on both representations.
                let images = cursor.image.representations.compactMap {
                    $0.cgImage(forProposedRect: nil, context: nil, hints: nil)
                }
                for scale in [1, 2] {
                    let w = icon.width * scale, h = icon.height * scale
                    let rep = try XCTUnwrap(images.first { $0.width == w && $0.height == h }, tool.rawValue)
                    let image = try XCTUnwrap(Bitmap(cg: rep, preserveMask: true))
                    XCTAssertEqual(image, icon.stretched(width: w, height: h), tool.rawValue)
                }
                XCTAssertFalse(paper.refresh())
                editor.legacyMode = false
                paper.refresh()
                paper.cursorUpdate(with: event)
                XCTAssertTrue(NSCursor.current === NSCursor.crosshair, tool.rawValue)
                XCTAssertTrue(paper.subviews.isEmpty)
            }
        }
        XCTAssertEqual(editor.image, original)
        XCTAssertTrue(editor.past.isEmpty && !editor.dirty)
    }

    @MainActor func testLegacyPreviewPixelsTrackThePointerAndLeaveTheDrawingAlone() async throws {
        _ = NSApplication.shared
        let previous = NSCursor.current
        let editor = Editor()
        let original = Bitmap(width: 64, height: 48, color: 0xffff0000)
        editor.reset(original)
        editor.foreground = 0xff0000ff
        editor.background = 0xff00ff00
        editor.legacyMode = true
        editor.zoom = 8
        let paper = Paper(editor)
        paper.setFrameSize(NSSize(width: 512, height: 384))
        let window = window(for: paper)
        defer { window.close(); previous.set() }
        let location = NSPoint(x: 166, y: 122)
        let event = try mouseEvent(in: paper, .mouseMoved, location)
        func preview() throws -> LegacyCursorPreview {
            try XCTUnwrap(paper.subviews.compactMap { $0 as? LegacyCursorPreview }.first)
        }
        func rendered() throws -> Bitmap {
            let view = try preview()
            XCTAssertNil(view.hitTest(.zero))
            var bitmap = Bitmap(width: Int(view.bounds.width), height: Int(view.bounds.height), color: 0)
            bitmap.draw { c in
                NSGraphicsContext.saveGraphicsState()
                defer { NSGraphicsContext.restoreGraphicsState() }
                c.translateBy(x: 0, y: view.bounds.height)
                c.scaleBy(x: 1, y: -1)
                NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
                view.draw(view.bounds)
            }
            return bitmap
        }

        for tool in [Tool.line, .bucket, .spray] {
            editor.choose(tool)
            paper.refresh()
            paper.mouseMoved(with: event)
            let glyph = LegacyCursor.drawing(for: tool)
            let data = try rendered()
            for p in glyph.inverse { XCTAssertEqual(data[p.x, p.y], 0xff00ffff) }
        }
        editor.choose(.eraser)
        paper.refresh()
        let view = try preview()
        XCTAssertEqual(view.frame, CGRect(x: 128, y: 88, width: 64, height: 64))
        let eraser = try rendered()
        XCTAssertEqual(eraser[0, 0], 0xff000000)
        XCTAssertEqual(eraser[1, 1], editor.background)
        XCTAssertEqual(eraser[63, 62], 0xff000000)
        XCTAssertEqual(eraser.pixels.filter { $0 == editor.background }.count, 62 * 62)
        editor.eraser = 10
        paper.refresh()
        XCTAssertEqual(view.frame, CGRect(x: 120, y: 80, width: 80, height: 80))

        editor.choose(.brush)
        for option in LegacyToolOption.choices(for: .brush).joined() {
            option.apply(to: editor)
            paper.refresh()
            let size = editor.brush, center = PixelPoint(size / 2, size / 2)
            var stamp = Bitmap(width: size, height: size, color: 0)
            stamp.line(center, center, color: editor.foreground, size: size, tip: editor.brushTip)
            let result = try rendered()
            XCTAssertEqual(result, stamp.stretched(width: size * 8, height: size * 8), option.label)
        }
        XCTAssertEqual(editor.image, original)
        XCTAssertTrue(editor.past.isEmpty && !editor.dirty)
        paper.rightMouseDown(with: try mouseEvent(in: paper, .rightMouseDown, location))
        let right = try rendered()
        XCTAssertTrue(right.pixels.contains(editor.background))
        XCTAssertFalse(right.pixels.contains(editor.foreground))
        paper.rightMouseUp(with: try mouseEvent(in: paper, .rightMouseUp, location))
        XCTAssertEqual(editor.past, [original])
        editor.undo()
        editor.choose(.zoom)
        paper.refresh()
        XCTAssertTrue(paper.subviews.isEmpty)
        editor.zoom = 1
        paper.setFrameSize(NSSize(width: 64, height: 48))
        paper.refresh()
        let edge = try mouseEvent(in: paper, .mouseMoved, NSPoint(x: 1, y: 1))
        paper.mouseMoved(with: edge)
        let lens = try rendered()
        XCTAssertEqual(lens[0, 0], 0xff00ffff)
        XCTAssertEqual(lens[1, 1], 0)
        paper.mouseExited(with: edge)
        XCTAssertTrue(paper.subviews.isEmpty)
        XCTAssertEqual(editor.image, original)
    }

    @MainActor func testLegacyPointerFollowsScrollingAndClearsOutsidePaper() async throws {
        _ = NSApplication.shared
        let previous = NSCursor.current
        let editor = Editor()
        editor.legacyMode = true
        editor.choose(.eraser)
        let paper = Paper(editor)
        let scroll = CanvasScrollView(frame: NSRect(x: 0, y: 0, width: 250, height: 190))
        scroll.documentView = paper
        let window = window(for: scroll)
        defer { window.close(); previous.set() }
        scroll.updatePaper()
        let event = try mouseEvent(in: paper, .mouseMoved, NSPoint(x: 60, y: 60))
        paper.mouseMoved(with: event)
        let eraser = try XCTUnwrap(paper.subviews.first as? LegacyCursorPreview)
        let initial = eraser.frame
        let frame = try XCTUnwrap(scroll.documentView)
        frame.scroll(NSPoint(x: 50, y: 40))
        XCTAssertEqual(eraser.frame, initial.offsetBy(dx: 50, dy: 40))
        let hidden = NSCursor.current
        paper.mouseDown(with: try mouseEvent(in: paper, .leftMouseDown, NSPoint(x: 110, y: 100)))
        paper.mouseUp(with: try mouseEvent(in: paper, .leftMouseUp, NSPoint(x: -1, y: 50)))
        XCTAssertNil(eraser.superview)
        XCTAssertFalse(NSCursor.current === hidden)
        paper.mouseMoved(with: event)
        XCTAssertTrue(NSCursor.current === hidden)
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: window)
        XCTAssertTrue(paper.subviews.isEmpty)
        XCTAssertFalse(NSCursor.current === hidden)

        editor.choose(.select)
        editor.selection = Selection(content: Bitmap(width: 30, height: 30), origin: PixelPoint(100, 90),
                                     underlay: editor.image)
        paper.refresh()
        paper.mouseMoved(with: event)
        let move = LegacyCursor.handle(.move, text: false)
        XCTAssertTrue(NSCursor.current === move)
        frame.scroll(.zero)
        XCTAssertFalse(NSCursor.current === move)
    }

    @MainActor func testLegacySelectionPointersFollowHandlesAndMaskedPixels() async throws {
        _ = NSApplication.shared
        let previous = NSCursor.current
        let editor = Editor()
        editor.reset(Bitmap(width: 96, height: 80))
        editor.legacyMode = true
        let paper = Paper(editor)
        let window = window(for: paper)
        defer { window.close(); previous.set() }
        for tool in [Tool.select, .lasso] {
            editor.choose(tool)
            var mask = Bitmap(width: 20, height: 12)
            if tool == .lasso { mask[3, 3] = 0 }
            editor.selection = Selection(content: mask, origin: PixelPoint(20, 20), underlay: editor.image)
            paper.refresh()
            for x in -1...1 {
                for y in -1...1 {
                    let point = NSPoint(x: [18, 30, 42][x + 1], y: [18, 26, 34][y + 1])
                    let action: TextBoxAction = x == 0 && y == 0 ? .move : .resize(horizontal: x, vertical: y)
                    paper.mouseMoved(with: try mouseEvent(in: paper, .mouseMoved, point))
                    XCTAssertTrue(NSCursor.current === LegacyCursor.handle(action, text: false))
                }
            }
            paper.mouseMoved(with: try mouseEvent(in: paper, .mouseMoved, NSPoint(x: 23, y: 23)))
            XCTAssertEqual(NSCursor.current === LegacyCursor.handle(.move, text: false), tool == .select)
            XCTAssertEqual(paper.subviews.isEmpty, tool == .select)
        }
    }

    @MainActor func testLegacyAndNativeMenusDispatchShiftCommandRedo() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        let native = PaintMenu.make(for: editor)
        let legacy = PaintMenu.legacyBar(for: editor)
        let event = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero,
            modifierFlags: [.command, .shift], timestamp: 0, windowNumber: 0, context: nil,
            characters: "Z", charactersIgnoringModifiers: "Z", isARepeat: false, keyCode: 6))
        editor.click(15, 17)
        let edited = editor.image
        for bar in [native, legacy] {
            editor.undo()
            XCTAssertTrue(editor.canRedo)
            let edit = try XCTUnwrap(bar.item(withTitle: "Edit")?.submenu)
            edit.update()
            XCTAssertTrue(edit.performKeyEquivalent(with: event))
            XCTAssertEqual(editor.image, edited)
            XCTAssertFalse(editor.canRedo)
        }
    }

    @MainActor func testLegacyCanvasHandlesPreviewCancelResizeAndUndo() async throws {
        _ = NSApplication.shared
        let e = Editor()
        e.legacyMode = true
        let original = Bitmap(width: 100, height: 80)
        e.reset(original)
        e.background = 0xffff0000
        let host = NSHostingView(rootView: PixelCanvas(editor: e))
        host.setFrameSize(NSSize(width: 320, height: 240))
        let window = window(for: host)
        defer { window.close() }
        let paper = try XCTUnwrap(findPaper(in: host))
        let frame = try XCTUnwrap(paper.superview as? LegacyPaperFrame)
        func event(_ type: NSEvent.EventType, _ x: Int, _ y: Int) throws -> NSEvent {
            let p = paper.convert(NSPoint(x: x, y: y), to: nil)
            return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: p, modifierFlags: [],
                timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
        }
        frame.mouseDown(with: try event(.leftMouseDown, -2, -2))
        frame.mouseDragged(with: try event(.leftMouseDragged, 25, 30))
        XCTAssertNil(e.canvasPreviewSize)
        frame.mouseUp(with: try event(.leftMouseUp, 25, 30))
        frame.mouseDown(with: try event(.leftMouseDown, 101, 40))
        frame.mouseDragged(with: try event(.leftMouseDragged, 74, 35))
        XCTAssertEqual(e.canvasPreviewSize, CGSize(width: 74, height: 80))
        XCTAssertEqual(e.image, original)
        frame.rightMouseDown(with: try event(.rightMouseDown, 74, 35))
        XCTAssertTrue(e.canPresent && !e.canUndo)
        e.zoom = 2
        let scroll = try XCTUnwrap(paper.enclosingScrollView as? CanvasScrollView)
        scroll.updatePaper()
        frame.mouseDown(with: try event(.leftMouseDown, 201, 161))
        frame.mouseDragged(with: try event(.leftMouseDragged, 235, 144))
        XCTAssertEqual(e.canvasPreviewSize, CGSize(width: 117, height: 72))
        frame.mouseUp(with: try event(.leftMouseUp, 235, 144))
        XCTAssertEqual(e.image.width, 117)
        XCTAssertEqual(e.image.height, 72)
        XCTAssertEqual(e.image[116, 10], 0xffff0000)
        e.undo()
        XCTAssertEqual(e.image, original)
        XCTAssertFalse(e.canUndo)
    }

    @MainActor func testLegacyScrollArrowsMoveOnlyTheirOwnAxis() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        editor.legacyMode = true
        let host = NSHostingView(rootView: PixelCanvas(editor: editor))
        host.setFrameSize(NSSize(width: 300, height: 240))
        let window = window(for: host)
        defer { window.close() }
        let paper = try XCTUnwrap(findPaper(in: host))
        let scroll = try XCTUnwrap(paper.enclosingScrollView)
        let horizontal = try XCTUnwrap(scroll.horizontalScroller as? LegacyScroller)
        let vertical = try XCTUnwrap(scroll.verticalScroller as? LegacyScroller)
        func click(_ bar: LegacyScroller, trailing: Bool) throws {
            let point = trailing ? NSPoint(x: bar.bounds.width - 7, y: bar.bounds.height - 7) : NSPoint(x: 7, y: 7)
            func event(_ type: NSEvent.EventType) throws -> NSEvent {
                try XCTUnwrap(NSEvent.mouseEvent(with: type, location: bar.convert(point, to: nil), modifierFlags: [],
                    timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            }
            bar.mouseDown(with: try event(.leftMouseDown))
            bar.mouseUp(with: try event(.leftMouseUp))
        }
        try click(horizontal, trailing: true)
        let right = scroll.contentView.bounds.origin
        XCTAssertTrue(right.x > 0 && right.y == 0)
        try click(vertical, trailing: true)
        let down = scroll.contentView.bounds.origin
        XCTAssertTrue(down.x == right.x && down.y > 0)
        try click(horizontal, trailing: false)
        try click(vertical, trailing: false)
        XCTAssertEqual(scroll.contentView.bounds.origin, NSPoint.zero)
        XCTAssertFalse(editor.dirty)
    }

    @MainActor func testDialogLayoutsDoNotApplyDrafts() async {
        _ = NSApplication.shared
        let editor = Editor()
        let original = editor.image
        for dialog in [Dialog.text, .attributes, .swatch, .transform, .transform] {
            let host = NSHostingView(rootView: EditorDialog(editor: editor, dialog: dialog))
            let size = host.fittingSize
            host.setFrameSize(size)
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(size.width, dialog == .text ? 460 : 380, dialog.rawValue)
            XCTAssertGreaterThan(size.height, 80, dialog.rawValue)
            XCTAssertTrue(editor.image == original)
            XCTAssertFalse(editor.dirty)
            if dialog == .transform { editor.selectAll() }
        }
    }

    @MainActor func testSwiftUISaveAccessoryAndPasteSheetLeaveTheDocumentUntouched() async {
        _ = NSApplication.shared
        let depth = BMPDepthSelection(.indexed)
        let host = NSHostingView(rootView: BMPDepthPicker(selection: depth))
        XCTAssertEqual(host.fittingSize, NSSize(width: 265, height: 28))
        host.rootView.$selection.depth.wrappedValue = .sixteen
        XCTAssertEqual(depth.depth, .sixteen)

        let editor = Editor()
        let original = Bitmap(width: 4, height: 4)
        editor.reset(original)
        editor.insert(Bitmap(width: 6, height: 4))
        let prompt = NSHostingView(rootView: PasteSizeDialog(editor: editor))
        XCTAssertEqual(prompt.fittingSize.width, 380)
        XCTAssertGreaterThan(prompt.fittingSize.height, 80)
        XCTAssertFalse(editor.canPresent)
        XCTAssertTrue(editor.image == original)
        editor.sheet = nil // Dismissing the sheet discards the pending bitmap.
        editor.resolvePaste(.enlarge)
        XCTAssertTrue(editor.canPresent)
        XCTAssertTrue(editor.image == original)
        XCTAssertFalse(editor.canUndo)
    }

    @MainActor func testToolPressDragReleaseAtActualSizeAndEightTimesZoom() async throws {
        for zoom in [1, 8] {
            let e = Editor()
            let blank = Bitmap(width: 80, height: 64)
            let paper = Paper(e)
            paper.setFrameSize(NSSize(width: 80 * zoom, height: 64 * zoom))
            let window = window(for: paper)
            defer { window.close() }

            func event(_ type: NSEvent.EventType, _ x: Int, _ y: Int,
                       _ flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
                let p = NSPoint(x: CGFloat((x + 1) * zoom) - 0.25, y: CGFloat(y * zoom) + 0.25)
                return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: paper.convert(p, to: nil),
                    modifierFlags: flags, timestamp: 0, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            }

            for (tool, count) in [(Tool.pencil, 8), (.brush, 106), (.eraser, 280), (.line, 21),
                                  (.rectangle, 20), (.ellipse, 16), (.rounded, 16), (.polygon, 20)] {
                e.reset(blank)
                e.zoom = zoom
                e.choose(tool)
                e.background = 0xffff0000
                let endY = tool.isShape && tool != .polygon ? 16 : 17
                paper.mouseDown(with: try event(.leftMouseDown, 10, 10, .shift))
                paper.mouseDragged(with: try event(.leftMouseDragged, 30, endY, .shift))
                let preview = e.image
                XCTAssertEqual(preview.pixels.filter { $0 != 0xffffffff }.count, count, tool.rawValue)
                paper.mouseUp(with: try event(.leftMouseUp, 30, endY, .shift))
                XCTAssertEqual(e.image, preview, tool.rawValue)
                e.undo()
                XCTAssertEqual(e.image, blank)
            }

            var sample = blank
            sample[10, 10] = 0xff000000
            sample[30, 17] = 0xff00ff00
            e.reset(sample)
            e.zoom = zoom
            e.choose(.bucket)
            e.choose(.sample)
            paper.rightMouseDown(with: try event(.rightMouseDown, 10, 10))
            paper.rightMouseDragged(with: try event(.rightMouseDragged, 30, 17))
            XCTAssertEqual(e.samplePreview, 0xff00ff00)
            XCTAssertEqual(e.background, 0xffff0000)
            paper.rightMouseUp(with: try event(.rightMouseUp, 30, 17))
            XCTAssertEqual(e.tool, .bucket)
            XCTAssertEqual(e.background, 0xff00ff00)
            paper.rightMouseDown(with: try event(.rightMouseDown, 10, 10))
            paper.rightMouseUp(with: try event(.rightMouseUp, 31, 17))
            XCTAssertEqual(e.image[10, 10], 0xff00ff00)
            XCTAssertEqual(e.image[31, 17], 0xffffffff)
            e.undo()
            e.choose(.spray)
            paper.mouseDown(with: try event(.leftMouseDown, 12, 12))
            paper.mouseDragged(with: try event(.leftMouseDragged, 46, 34))
            paper.rightMouseDown(with: try event(.rightMouseDown, 46, 34))
            paper.mouseUp(with: try event(.leftMouseUp, 46, 34))
            paper.rightMouseUp(with: try event(.rightMouseUp, 46, 34))
            processEvents(for: 0.12)
            XCTAssertEqual(e.image, sample)
            XCTAssertFalse(e.canUndo)
            e.choose(.zoom)
            paper.mouseDown(with: try event(.leftMouseDown, 12, 12))
            paper.mouseUp(with: try event(.leftMouseUp, 46, 34))
            XCTAssertEqual(e.zoom, zoom == 1 ? 4 : 1)
            XCTAssertEqual(e.zoomAnchor, .init(12, 12))
            XCTAssertEqual(e.tool, .spray)
        }
    }

    @MainActor func testCurveAtActualSizeAndEightTimesZoom() async throws {
        for zoom in [1, 8] {
            let editor = Editor()
            let blank = Bitmap(width: 80, height: 64)
            editor.reset(blank)
            editor.zoom = zoom
            editor.choose(.curve)
            let paper = Paper(editor)
            paper.setFrameSize(NSSize(width: 80 * zoom, height: 64 * zoom))
            let window = window(for: paper)
            defer { window.close() }

            func event(_ type: NSEvent.EventType, _ x: Int, _ y: Int) throws -> NSEvent {
                let p = NSPoint(x: CGFloat((x + 1) * zoom) - 0.25, y: CGFloat(y * zoom) + 0.25)
                return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: paper.convert(p, to: nil),
                    modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            }
            func drag(_ x: Int, _ y: Int, _ u: Int, _ v: Int) throws {
                paper.mouseDown(with: try event(.leftMouseDown, x, y))
                paper.mouseDragged(with: try event(.leftMouseDragged, u, v))
                paper.mouseUp(with: try event(.leftMouseUp, u, v))
            }
            func click(_ x: Int, _ y: Int) throws {
                paper.mouseDown(with: try event(.leftMouseDown, x, y))
                paper.mouseUp(with: try event(.leftMouseUp, x, y))
            }
            try drag(10, 30, 70, 30)
            XCTAssertEqual(editor.image.pixels.filter { $0 == editor.foreground }.count, 60)
            try drag(40, 30, 40, 2)
            XCTAssertEqual(editor.image[40, 9], editor.foreground)
            XCTAssertTrue(editor.past.isEmpty)
            try drag(55, 30, 55, 60)
            XCTAssertEqual(editor.image[60, 39], editor.foreground)
            XCTAssertEqual(editor.image.pixels.filter { $0 == editor.foreground }.count, 62)
            XCTAssertEqual(editor.past, [blank])
            editor.undo()
            XCTAssertEqual(editor.image, blank)

            // A pair of clicks sends two press/release pairs and no drag events.
            try click(10, 30)
            XCTAssertEqual(editor.image[10, 30], editor.foreground)
            paper.mouseMoved(with: try event(.mouseMoved, 60, 10))
            try click(70, 30)
            XCTAssertEqual(editor.image.pixels.filter { $0 == editor.foreground }.count, 61)
            for x in 10...70 { XCTAssertEqual(editor.image[x, 30], editor.foreground) }
            try click(40, 2)
            XCTAssertEqual(editor.image[40, 9], editor.foreground)
            XCTAssertTrue(editor.past.isEmpty)
            try click(55, 60)
            XCTAssertEqual(editor.image[60, 39], editor.foreground)
            XCTAssertEqual(editor.image[70, 30], editor.foreground)
            XCTAssertEqual(editor.past, [blank])
            XCTAssertEqual(editor.toolTip, Tool.curve.tip)
            editor.undo()
            XCTAssertEqual(editor.image, blank)

            // Deliberately return to the start while holding the button to draw a loop.
            paper.mouseDown(with: try event(.leftMouseDown, 10, 30))
            paper.mouseDragged(with: try event(.leftMouseDragged, 70, 30))
            paper.mouseUp(with: try event(.leftMouseUp, 10, 30))
            XCTAssertEqual(editor.image, blank)
            try click(70, 30)
            XCTAssertEqual(editor.image.pixels.filter { $0 == editor.foreground }.count, 46)
            XCTAssertEqual(editor.image[55, 30], editor.foreground)
            XCTAssertEqual(editor.image[56, 30], editor.background)
            try click(40, 2)
            XCTAssertEqual(editor.past, [blank])
            XCTAssertEqual(editor.image.pixels.filter { $0 == editor.foreground }.count, 71)
            editor.undo()
            XCTAssertEqual(editor.image, blank)
        }
    }

    @MainActor func testTypingInTheDraggedTextBoxAndChangingTools() async throws {
        let editor = Editor()
        let blank = Bitmap(width: 140, height: 100)
        editor.reset(blank)
        editor.choose(.text)
        let host = NSHostingView(rootView: Workspace(editor: editor))
        host.setFrameSize(NSSize(width: 920, height: 655))
        let window = window(for: host)
        defer { window.close() }
        let paper = try XCTUnwrap(findPaper(in: host))
        editor.requestFocus = nil
        let scroll = try XCTUnwrap(paper.enclosingScrollView as? CanvasScrollView)
        func event(_ type: NSEvent.EventType, _ x: Int, _ y: Int) throws -> NSEvent {
            let p = NSPoint(x: x, y: y)
            return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: paper.convert(p, to: nil),
                modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
        }
        paper.mouseDown(with: try event(.leftMouseDown, 10, 10))
        paper.mouseDragged(with: try event(.leftMouseDragged, 115, 56))
        paper.mouseUp(with: try event(.leftMouseUp, 115, 56))
        host.layoutSubtreeIfNeeded()
        let view = try XCTUnwrap(paper.subviews.compactMap { $0 as? NSTextView }.first)
        XCTAssertTrue(window.firstResponder === view)
        XCTAssertEqual(view.frame, CGRect(x: 10, y: 10, width: 105, height: 46))
        editor.textDraft?.size = "0"
        view.insertText("hi", replacementRange: view.selectedRange())
        paper.mouseDown(with: try event(.leftMouseDown, 125, 70))
        paper.mouseUp(with: try event(.leftMouseUp, 125, 70))
        XCTAssertTrue(window.firstResponder === view)
        XCTAssertTrue(editor.past.isEmpty)
        editor.textDraft?.size = "11"
        view.insertNewline(nil)
        view.insertText("hi", replacementRange: view.selectedRange())
        XCTAssertEqual(editor.textDraft?.text, "hi\nhi")
        XCTAssertEqual(editor.image, blank)
        editor.zoom = 4
        scroll.updatePaper()
        XCTAssertEqual(view.frame, CGRect(x: 40, y: 40, width: 420, height: 184))
        XCTAssertEqual(view.string, "hi\nhi")
        editor.choose(.pencil)
        scroll.updatePaper()
        // Let SwiftUI complete a layout pass after the toolbar disappears.
        processEvents(for: 0.1)
        XCTAssertNil(view.superview)
        XCTAssertTrue(window.firstResponder === paper)
        XCTAssertNotEqual(editor.image, blank)
        XCTAssertEqual(editor.past, [blank])
        editor.undo()
        XCTAssertEqual(editor.image, blank)
        XCTAssertFalse(window.isVisible)
    }

    @MainActor func testTextPreviewKeepsItsPixelsOnInsertionAndZoom() async throws {
        let editor = Editor()
        let paper = Paper(editor)
        let host = NSView(frame: CGRect(x: 0, y: 0, width: 560, height: 500))
        host.addSubview(paper)
        let window = window(for: host)
        defer { window.close() }

        func capture(_ area: CGRect) throws -> Bitmap {
            let rep = try XCTUnwrap(paper.bitmapImageRepForCachingDisplay(in: area))
            paper.cacheDisplay(in: area, to: rep)
            return try XCTUnwrap(Bitmap(cg: try XCTUnwrap(rep.cgImage)))
        }

        for legacy in [false, true] {
            for (opaque, mono) in [(false, false), (true, false), (true, true), (false, true)] {
                let blank = Bitmap(width: 132, height: 118, color: mono ? 0xffffffff : 0xffcceeff)
                editor.reset(blank, depth: mono ? .monochrome : .trueColor)
                editor.legacyMode = legacy
                editor.choose(.text)
                editor.foreground = mono ? 0xff555555 : 0xff990000
                editor.background = mono ? 0xffbbbbbb : 0xffffff99
                editor.opaque = opaque
                editor.stroke(from: .init(7, 6), to: .init(107, 112))
                editor.textDraft?.size = opaque ? "21" : "11"
                editor.textDraft?.underline = !opaque
                editor.textDraft?.bold = mono
                editor.textDraft?.italic = mono
                paper.refresh()
                let view = try XCTUnwrap(paper.subviews.compactMap { $0 as? NSTextView }.first)
                view.insertText("Meet at the pier\nFriday at sunset", replacementRange: view.selectedRange())
                // Hide the blinking caret and exclude the box frame and handles.
                window.makeFirstResponder(paper)
                let area = try XCTUnwrap(editor.textInterior).insetBy(dx: 2, dy: 2)
                func sample(_ zoom: Int) throws -> Bitmap {
                    editor.zoom = zoom
                    paper.setFrameSize(NSSize(width: blank.width * zoom, height: blank.height * zoom))
                    paper.refresh()
                    paper.layoutSubtreeIfNeeded()
                    let scale = CGFloat(zoom)
                    return try capture(area.applying(CGAffineTransform(scaleX: scale, y: scale)))
                }
                let original = try sample(1)
                let enlarged = try sample(4)
                XCTAssertEqual(Set(original.pixels).count, 2)
                XCTAssertTrue(original.stretched(width: enlarged.width, height: enlarged.height) == enlarged)
                XCTAssertTrue(editor.image == blank)
                XCTAssertTrue(editor.commitText())
                XCTAssertTrue(try sample(4) == enlarged)
                XCTAssertTrue(try sample(1) == original)
                editor.undo()
                XCTAssertTrue(editor.image == blank)
            }
        }
    }

    @MainActor func testTextSelectionStaysOverTheWrappedWord() async throws {
        let editor = Editor()
        editor.reset(Bitmap(width: 100, height: 80))
        editor.choose(.text)
        let paper = Paper(editor)
        let window = window(for: paper)
        defer { window.close() }
        editor.stroke(from: .init(7, 5), to: .init(71, 70))
        paper.refresh()
        let view = try XCTUnwrap(paper.subviews.compactMap { $0 as? NSTextView }.first)
        view.insertText("Meet at the pier\nFriday at sunset", replacementRange: view.selectedRange())
        let word = NSRange(location: 12, length: 4)
        view.setSelectedRange(word)
        let manager = try XCTUnwrap(view.layoutManager)
        let container = try XCTUnwrap(view.textContainer)
        manager.ensureLayout(for: container)
        let glyphs = manager.glyphRange(forCharacterRange: word, actualCharacterRange: nil)
        let rect = manager.boundingRect(forGlyphRange: glyphs, in: container)
        let origin = view.textContainerOrigin
        let selected = paper.convert(rect.offsetBy(dx: origin.x, dy: origin.y), from: view)
        XCTAssertTrue(editor.commitText())

        // The narrow box puts just “pier” on line two. Its pixels must lie
        // under the native selection, at the same offset as a standalone word.
        let standalone = Editor()
        standalone.reset(Bitmap(width: 100, height: 80))
        standalone.choose(.text)
        standalone.stroke(from: .init(7, 19), to: .init(71, 70))
        standalone.textDraft?.text = "pier"
        XCTAssertTrue(standalone.commitText())
        let reference = standalone.image
        let result = editor.image
        let ink = reference.pixels.indices.filter { reference.pixels[$0] == standalone.foreground }
        XCTAssertFalse(ink.isEmpty)
        XCTAssertTrue(ink.allSatisfy {
            selected.contains(CGPoint(x: $0 % result.width, y: $0 / result.width)) &&
                result.pixels[$0] == reference.pixels[$0]
        })
    }

    @MainActor private func mouseEvent(in paper: Paper, _ type: NSEvent.EventType, _ pt: NSPoint) throws -> NSEvent {
        let window = try XCTUnwrap(paper.window)
        return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: paper.convert(pt, to: nil),
            modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
            context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
    }

    @MainActor func testEightTextHandlesKeepTypingFocusAndSelectionAtBothZoomLimits() async throws {
        let previous = NSCursor.current
        defer { previous.set() }
        let editor = Editor()
        let blank = Bitmap(width: 100, height: 72)
        editor.reset(blank)
        editor.choose(.text)
        let host = NSHostingView(rootView: PixelCanvas(editor: editor))
        host.setFrameSize(NSSize(width: 860, height: 640))
        let window = window(for: host)
        defer { window.close() }
        let paper = try XCTUnwrap(findPaper(in: host))
        let scroll = try XCTUnwrap(paper.enclosingScrollView as? CanvasScrollView)

        for legacy in [false, true] {
            editor.legacyMode = legacy
            for zoom in [1, 8] {
                editor.zoom = zoom
                scroll.updatePaper()
                let z = CGFloat(zoom)
                for x in -1...1 {
                    for y in -1...1 where x != 0 || y != 0 {
                        editor.stroke(from: .init(16, 16), to: .init(80, 56))
                        scroll.updatePaper()
                        let view = try XCTUnwrap(paper.subviews.compactMap { $0 as? NSTextView }.first)
                        view.insertText("a test", replacementRange: view.selectedRange())
                        let selection = NSRange(location: 2, length: 4)
                        view.setSelectedRange(selection)
                        let frame = view.frame
                        let middle = NSPoint(x: frame.midX, y: frame.midY)
                        XCTAssertTrue(paper.hitTest(paper.convert(middle, to: paper.superview)) === view)

                        // Grab the visible square off center, then move on both axes.
                        let start = NSPoint(x: [frame.minX - 1, frame.midX, frame.maxX + 1][x + 1],
                                            y: [frame.minY - 1, frame.midY, frame.maxY + 1][y + 1])
                        let end = NSPoint(x: start.x + 5 * z, y: start.y + 3 * z)
                        let target = try XCTUnwrap(paper.hitTest(paper.convert(start, to: paper.superview)))
                        XCTAssertTrue(target === paper)
                        let action = TextBoxAction.resize(horizontal: x, vertical: y)
                        paper.mouseMoved(with: try mouseEvent(in: paper, .mouseMoved, start))
                        let expected = legacy ? LegacyCursor.handle(action, text: true) : action.cursor
                        XCTAssertTrue(NSCursor.current === expected)
                        target.mouseDown(with: try mouseEvent(in: paper, .leftMouseDown, start))
                        XCTAssertEqual(editor.textDragAction, action)
                        target.mouseDragged(with: try mouseEvent(in: paper, .leftMouseDragged, end))
                        let box = CGRect(x: x < 0 ? 21 : 16, y: y < 0 ? 19 : 16,
                                         width: 64 + 5 * x, height: 40 + 3 * y)
                        XCTAssertEqual(editor.textInterior, box)
                        XCTAssertEqual(view.frame, box.applying(CGAffineTransform(scaleX: z, y: z)))
                        target.mouseUp(with: try mouseEvent(in: paper, .leftMouseUp, end))
                        XCTAssertFalse(editor.hasActiveGesture)
                        XCTAssertTrue(window.firstResponder === view)
                        XCTAssertEqual(view.selectedRange(), selection)
                        view.insertText("box", replacementRange: view.selectedRange())
                        XCTAssertEqual(editor.textDraft?.text, "a box")
                        XCTAssertEqual(editor.image, blank)
                        XCTAssertTrue(editor.past.isEmpty)
                        editor.cancel()
                        scroll.updatePaper()
                        XCTAssertNil(view.superview)
                        XCTAssertTrue(paper.subviews.allSatisfy { !($0 is TextBoxHandle) })
                    }
                }
            }
        }
    }

    @MainActor func testTextBordersMoveTheLiveEditorInBothLayoutsAndAfterScrolling() async throws {
        let editor = Editor()
        let blank = Bitmap(width: 200, height: 110)
        editor.reset(blank)
        editor.choose(.text)
        let host = NSHostingView(rootView: PixelCanvas(editor: editor))
        host.setFrameSize(NSSize(width: 900, height: 655))
        let window = window(for: host)
        let previous = NSCursor.current
        defer { previous.set(); window.close() }
        let paper = try XCTUnwrap(findPaper(in: host))
        let scroll = try XCTUnwrap(paper.enclosingScrollView as? CanvasScrollView)

        for legacy in [false, true] {
            editor.legacyMode = legacy
            for zoom in [1, 8] {
                editor.zoom = zoom
                scroll.updatePaper()
                if zoom == 8 {
                    scroll.documentView?.scroll(NSPoint(x: 320, y: 80))
                    XCTAssertGreaterThan(paper.visibleRect.minX, 0)
                }
                let z = CGFloat(zoom)
                let box = CGRect(x: 60, y: 32, width: 72, height: 44)
                let frame = box.applying(CGAffineTransform(scaleX: z, y: z))
                let borders = [
                    NSPoint(x: frame.minX + 16 * z, y: frame.minY + 1),
                    NSPoint(x: frame.minX + 16 * z, y: frame.maxY - 1),
                    NSPoint(x: frame.minX - 2, y: frame.minY + 11 * z),
                    NSPoint(x: frame.maxX + 2, y: frame.minY + 11 * z)
                ]
                for start in borders {
                    editor.stroke(from: .init(60, 32), to: .init(132, 76))
                    scroll.updatePaper()
                    let view = try XCTUnwrap(window.firstResponder as? NSTextView)
                    view.insertText("one two", replacementRange: view.selectedRange())
                    let selected = NSRange(location: 4, length: 3)
                    view.setSelectedRange(selected)
                    let target = try XCTUnwrap(paper.hitTest(paper.convert(start, to: paper.superview)))
                    XCTAssertTrue(target === paper)
                    paper.mouseMoved(with: try mouseEvent(in: paper, .mouseMoved, start))
                    let expected = legacy ? LegacyCursor.handle(.move, text: true) : TextBoxAction.move.cursor
                    XCTAssertTrue(NSCursor.current === expected)
                    let end = NSPoint(x: start.x + 7 * z, y: start.y + 5 * z)
                    target.mouseDown(with: try mouseEvent(in: paper, .leftMouseDown, start))
                    XCTAssertEqual(editor.textDragAction, .move)
                    target.mouseDragged(with: try mouseEvent(in: paper, .leftMouseDragged, end))
                    XCTAssertEqual(view.frame, frame.offsetBy(dx: 7 * z, dy: 5 * z))
                    target.mouseUp(with: try mouseEvent(in: paper, .leftMouseUp, end))
                    XCTAssertNil(editor.textDragAction)
                    XCTAssertEqual(editor.textInterior, box.offsetBy(dx: 7, dy: 5))
                    XCTAssertTrue(window.firstResponder === view)
                    XCTAssertEqual(view.selectedRange(), selected)
                    let inside = NSPoint(x: view.frame.midX, y: view.frame.midY)
                    paper.mouseMoved(with: try mouseEvent(in: paper, .mouseMoved, inside))
                    XCTAssertTrue(NSCursor.current === NSCursor.iBeam)
                    XCTAssertTrue(paper.hitTest(paper.convert(inside, to: paper.superview)) === view)
                    view.insertText("more", replacementRange: view.selectedRange())
                    XCTAssertEqual(editor.textDraft?.text, "one more")
                    XCTAssertEqual(editor.image, blank)
                    XCTAssertTrue(editor.past.isEmpty)
                    editor.cancel()
                    scroll.updatePaper()
                }
            }
        }
    }

    @MainActor func testTextMoveFromShortBorderCanBeCanceledAndResizedToRewrap() async throws {
        let editor = Editor()
        editor.reset(Bitmap(width: 200, height: 110))
        editor.choose(.text)
        let paper = Paper(editor)
        let window = window(for: paper)
        let previous = NSCursor.current
        defer { previous.set(); window.close() }
        editor.click(20, 20)
        paper.refresh()
        let view = try XCTUnwrap(window.firstResponder as? NSTextView)
        let original = view.frame
        view.insertText("Hi", replacementRange: view.selectedRange())

        // Even a click-sized box has a gap between the top left and left grips.
        let start = NSPoint(x: 20, y: 23)
        let end = NSPoint(x: 60, y: 43)
        let hit = try XCTUnwrap(paper.hitTest(paper.convert(start, to: paper.superview)))
        XCTAssertTrue(hit === paper)
        hit.mouseDown(with: try mouseEvent(in: paper, .leftMouseDown, start))
        XCTAssertEqual(editor.textDragAction, .move)
        hit.mouseDragged(with: try mouseEvent(in: paper, .leftMouseDragged, end))
        XCTAssertEqual(view.frame, original.offsetBy(dx: 40, dy: 20))
        hit.rightMouseDown(with: try mouseEvent(in: paper, .rightMouseDown, end))
        hit.mouseUp(with: try mouseEvent(in: paper, .leftMouseUp, end))
        XCTAssertEqual(view.frame, original)
        XCTAssertTrue(window.firstResponder === view)
        XCTAssertEqual(view.string, "Hi")

        hit.mouseDown(with: try mouseEvent(in: paper, .leftMouseDown, start))
        hit.mouseUp(with: try mouseEvent(in: paper, .leftMouseUp, end))
        let moved = view.frame
        view.insertText(" from here", replacementRange: view.selectedRange())
        paper.refresh()
        let manager = try XCTUnwrap(view.layoutManager)
        let container = try XCTUnwrap(view.textContainer)
        manager.ensureLayout(for: container)
        let wrapped = manager.usedRect(for: container).height
        let edge = NSPoint(x: view.frame.maxX, y: view.frame.midY)
        paper.mouseDown(with: try mouseEvent(in: paper, .leftMouseDown, edge))
        paper.mouseUp(with: try mouseEvent(in: paper, .leftMouseUp, NSPoint(x: edge.x + 80, y: edge.y)))
        manager.ensureLayout(for: container)
        XCTAssertLessThan(manager.usedRect(for: container).height, wrapped)
        XCTAssertEqual(view.frame.origin, moved.origin)
        XCTAssertEqual(editor.textDraft?.text, "Hi from here")
        XCTAssertTrue(editor.past.isEmpty)
    }

    @MainActor func testTextCursorArrowsFollowTheSelectedAxes() async throws {
        _ = NSApplication.shared
        XCTAssertTrue(TextBoxAction.resize(horizontal: 1, vertical: 0).cursor === NSCursor.resizeLeftRight)
        XCTAssertTrue(TextBoxAction.resize(horizontal: 0, vertical: -1).cursor === NSCursor.resizeUpDown)
        // Check the drawn arrow shafts in top-left bitmap coordinates. This
        // catches a flipped diagonal even if the two cursor objects are distinct.
        func hasInk(_ action: TextBoxAction, _ dx: Int, _ dy: Int) throws -> Bool {
            let cursor = action.cursor
            let data = try XCTUnwrap(cursor.image.tiffRepresentation)
            let rep = try XCTUnwrap(NSBitmapImageRep(data: data))
            let bitmap = try XCTUnwrap(Bitmap(cg: try XCTUnwrap(rep.cgImage), preserveMask: true))
            let scale = CGFloat(bitmap.width) / cursor.image.size.width
            let x = Int((cursor.hotSpot.x + CGFloat(dx)) * scale)
            let y = Int((cursor.hotSpot.y + CGFloat(dy)) * scale)
            return bitmap[x, y] != 0 && bitmap[x, y] & 0xff < 128
        }
        for x in [-1, 1] {
            XCTAssertTrue(try hasInk(.move, 7 * x, 0))
            XCTAssertTrue(try hasInk(.move, 0, 7 * x))
            for y in [-1, 1] {
                let grip = TextBoxAction.resize(horizontal: x, vertical: y)
                XCTAssertTrue(try hasInk(grip, 4 * x, 4 * y))
                XCTAssertFalse(try hasInk(grip, 4 * x, -4 * y))
            }
        }
    }

    @MainActor func testEscapeDuringTextResizeAtCanvasEdgeKeepsTheDraft() async throws {
        let editor = Editor()
        editor.reset(Bitmap(width: 120, height: 80))
        editor.choose(.text)
        let paper = Paper(editor)
        let window = window(for: paper)
        defer { window.close() }
        editor.stroke(from: .init(0, 0), to: .init(120, 80))
        paper.refresh()
        let view = try XCTUnwrap(window.firstResponder as? NSTextView)
        view.insertText("Keep", replacementRange: view.selectedRange())
        let frame = view.frame
        let corner = NSPoint(x: 1, y: 1)
        let target = try XCTUnwrap(paper.hitTest(paper.convert(corner, to: paper.superview)))
        XCTAssertTrue(target === paper)
        let destination = NSPoint(x: 21, y: 11)
        target.mouseDown(with: try mouseEvent(in: paper, .leftMouseDown, corner))
        target.mouseDragged(with: try mouseEvent(in: paper, .leftMouseDragged, destination))
        XCTAssertEqual(view.frame, CGRect(x: 20, y: 10, width: 100, height: 70))
        let escape = try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [],
            timestamp: 0, windowNumber: window.windowNumber, context: nil, characters: "\u{1B}",
            charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53))
        view.keyDown(with: escape)
        target.mouseUp(with: try mouseEvent(in: paper, .leftMouseUp, destination))
        XCTAssertEqual(view.frame, frame)
        XCTAssertTrue(window.firstResponder === view)
        view.insertText(" typing", replacementRange: view.selectedRange())
        XCTAssertEqual(editor.textDraft?.text, "Keep typing")
        view.keyDown(with: escape)
        XCTAssertNil(editor.textDraft)
        XCTAssertNil(view.superview)
        XCTAssertFalse(editor.dirty)
    }

    @MainActor private func processEvents(for interval: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(interval))
    }

    @MainActor func testAirbrushBuildsUpWhileHeldAndStopsOnRelease() async throws {
        let editor = Editor()
        let blank = Bitmap(width: 48, height: 48)
        editor.reset(blank)
        editor.choose(.spray)
        let point = PixelPoint(24, 24)
        editor.down(point, right: false, option: false, clicks: 1)
        let initial = editor.image
        let deadline = Date().addingTimeInterval(2)
        while editor.image == initial && Date() < deadline {
            processEvents(for: 0.03)
        }
        editor.up(point, shift: false)
        let final = editor.image
        XCTAssertGreaterThan(final.pixels.filter { $0 == editor.foreground }.count,
                             initial.pixels.filter { $0 == editor.foreground }.count)
        processEvents(for: 0.12)
        XCTAssertEqual(editor.image, final)
        XCTAssertEqual(editor.past, [blank])
    }

    @MainActor func testMouseCoordinatesButtonsModifiersAndTracking() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        editor.reset(Bitmap(width: 32, height: 24))
        editor.zoom = 4
        editor.background = 0xff123456
        let paper = Paper(editor)
        paper.setFrameSize(NSSize(width: 128, height: 96))
        let window = window(for: paper)
        defer { window.close() }
        XCTAssertTrue(paper.isFlipped && paper.acceptsFirstResponder && paper.isOpaque)
        paper.updateTrackingAreas()
        paper.updateTrackingAreas()
        XCTAssertEqual(paper.trackingAreas.filter { ($0.owner as? Paper) === paper }.count, 1)

        func mouse(_ type: NSEvent.EventType, _ x: Int, _ y: Int,
                   _ flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
            let point = NSPoint(x: x * 4 + 3, y: y * 4 + 1)
            return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: paper.convert(point, to: nil),
                modifierFlags: flags, timestamp: 0, windowNumber: window.windowNumber,
                context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
        }

        paper.mouseMoved(with: try mouse(.mouseMoved, 2, 3))
        XCTAssertEqual(editor.cursor, PixelPoint(2, 3))
        paper.mouseDown(with: try mouse(.leftMouseDown, 2, 3))
        paper.mouseDragged(with: try mouse(.leftMouseDragged, 6, 3))
        paper.mouseUp(with: try mouse(.leftMouseUp, 6, 3))
        XCTAssertTrue(window.firstResponder === paper)
        XCTAssertEqual(editor.image[4, 3], editor.foreground)
        XCTAssertEqual(editor.cursor, PixelPoint(6, 3))
        paper.rightMouseDown(with: try mouse(.rightMouseDown, 2, 4))
        paper.rightMouseDragged(with: try mouse(.rightMouseDragged, 6, 4))
        paper.rightMouseUp(with: try mouse(.rightMouseUp, 6, 4))
        XCTAssertEqual(editor.image[4, 4], editor.background)
        editor.choose(.line)
        paper.mouseDown(with: try mouse(.leftMouseDown, 2, 6, .control))
        paper.mouseDragged(with: try mouse(.leftMouseDragged, 8, 7, .shift))
        paper.mouseUp(with: try mouse(.leftMouseUp, 8, 7, .shift))
        XCTAssertEqual(editor.image[8, 6], editor.background)
        XCTAssertEqual(editor.image[8, 7], 0xffffffff)
        XCTAssertEqual(editor.past.count, 3)
        let drawing = editor.image
        for tool in [Tool.lasso, .select] {
            editor.choose(tool)
            paper.mouseDown(with: try mouse(.leftMouseDown, 1, 1))
            paper.mouseDragged(with: try mouse(.leftMouseDragged, 10, 1))
            paper.mouseUp(with: try mouse(.leftMouseUp, 10, 10))
            let content = try XCTUnwrap(editor.selection).content
            XCTAssertEqual(content[1, 8], tool == .lasso ? 0 : drawing[2, 9])
            paper.mouseDown(with: try mouse(.leftMouseDown, 2, 9))
            paper.mouseDragged(with: try mouse(.leftMouseDragged, 6, 9))
            XCTAssertEqual(editor.selection != nil, tool == .select)
            editor.cancel()
            XCTAssertNil(editor.marquee)
            XCTAssertNil(editor.selection)
            XCTAssertEqual(editor.image, drawing)
        }
        paper.mouseExited(with: try XCTUnwrap(NSEvent.enterExitEvent(with: .mouseExited, location: .zero,
            modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber, context: nil,
            eventNumber: 2, trackingNumber: 0, userData: nil)))
        XCTAssertNil(editor.cursor)
    }

    @MainActor func testWheelAndPinchZoomInScrolledCanvas() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        let host = NSHostingView(rootView: PixelCanvas(editor: editor))
        host.setFrameSize(NSSize(width: 300, height: 240))
        let window = window(for: host)
        defer { window.close() }
        let paper = try XCTUnwrap(findPaper(in: host))
        let scroll = try XCTUnwrap(paper.enclosingScrollView as? CanvasScrollView)

        func wheel(_ amount: Int32, command: Bool) throws {
            let raw = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .line,
                                            wheelCount: 1, wheel1: amount, wheel2: 0, wheel3: 0))
            raw.flags = command ? .maskCommand : []
            let event = try XCTUnwrap(NSEvent(cgEvent: raw))
            scroll.scrollWheel(with: event)
        }
        try wheel(-1, command: false)
        XCTAssertEqual(editor.zoom, 1)
        try wheel(1, command: true)
        XCTAssertEqual(editor.zoom, 2)
        try wheel(-1, command: true)
        XCTAssertEqual(editor.zoom, 1)

        paper.scroll(NSPoint(x: 125, y: 80))
        let pixel = NSPoint(x: 207.5, y: 131.5)
        let pointer = paper.convert(pixel, to: nil)
        for (delta, level) in [(0.2, 2), (0.2, 4), (0.2, 6), (0.2, 8), (0.2, 8), (-0.2, 6)] {
            scroll.pinch(CGFloat(delta), phase: .changed, at: pointer)
            XCTAssertEqual(editor.zoom, level)
            XCTAssertEqual(paper.frame.width, CGFloat(editor.image.width * level))
            let point = paper.convert(pointer, from: nil)
            XCTAssertEqual(point.x / CGFloat(level), pixel.x, accuracy: 1)
            XCTAssertEqual(point.y / CGFloat(level), pixel.y, accuracy: 1)
        }
        scroll.pinch(0, phase: .ended, at: pointer)
        host.layoutSubtreeIfNeeded()
        XCTAssertFalse(editor.dirty)
        XCTAssertFalse(editor.canUndo)
        XCTAssertNil(editor.zoomAnchor)
        XCTAssertEqual(scroll.magnification, 1, "Only the pixel canvas should scale")
    }

    @MainActor func testEscapeReturnAndDeletionAreSelectionAware() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        let blank = Bitmap(width: 12, height: 8)
        editor.reset(blank)
        let paper = Paper(editor)
        func press(_ code: UInt16) throws {
            paper.keyDown(with: try XCTUnwrap(NSEvent.keyEvent(with: .keyDown, location: .zero,
                modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
                characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: code)))
        }
        editor.down(PixelPoint(3, 2), right: false, option: false, clicks: 1)
        XCTAssertTrue(editor.dirty)
        editor.bitmapVisible = true
        try press(53)
        XCTAssertFalse(editor.bitmapVisible)
        XCTAssertTrue(editor.dirty)
        try press(53) // Escape cancels a stroke in progress.
        XCTAssertEqual(editor.image, blank)
        XCTAssertTrue(editor.past.isEmpty)
        editor.click(3, 2)
        let marked = editor.image
        editor.selectAll()
        try press(36) // Return commits a selection.
        XCTAssertNil(editor.selection)
        for code: UInt16 in [51, 117] {
            try press(code)
            XCTAssertEqual(editor.image, marked)
            editor.selectAll()
            try press(code)
            XCTAssertNil(editor.selection)
            XCTAssertEqual(editor.image, blank)
            editor.undo()
        }
    }

    @MainActor private func raster(_ paper: Paper, zoom: Int, grid: Bool, tiled: Bool = false) throws -> Data {
        let editor = paper.editor
        editor.zoom = zoom
        editor.grid = grid
        let width = editor.image.width * zoom, height = editor.image.height * zoom
        paper.setFrameSize(NSSize(width: width, height: height))
        paper.refresh()
        let context = try XCTUnwrap(CGContext(data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        // The flipped flag describes the view. Supply the actual top-left
        // transform AppKit would install before calling Paper.draw.
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        if tiled {
            let split = min(13, width / 2 + 1)
            for tile in [CGRect(x: 0, y: 0, width: split, height: height),
                         CGRect(x: split, y: 0, width: width - split, height: height)] {
                context.saveGState()
                context.clip(to: tile)
                paper.draw(tile)
                context.restoreGState()
            }
        } else {
            paper.draw(paper.bounds)
        }
        return Data(bytes: try XCTUnwrap(context.data), count: width * height * 4)
    }

    @MainActor func testGridAndSelectionAreDisplayOnly() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        editor.reset(Bitmap(width: 12, height: 8))
        let paper = Paper(editor)
        let original = editor.image
        XCTAssertEqual(try raster(paper, zoom: 2, grid: false), try raster(paper, zoom: 2, grid: true))
        let plain = try raster(paper, zoom: 4, grid: false)
        XCTAssertNotEqual(plain, try raster(paper, zoom: 4, grid: true))
        editor.marquee = CGRect(x: 1, y: 1, width: 5, height: 3)
        XCTAssertNotEqual(plain, try raster(paper, zoom: 4, grid: false))
        for zoom in [4, 6, 8] {
            XCTAssertEqual(try raster(paper, zoom: zoom, grid: true), try raster(paper, zoom: zoom, grid: true, tiled: true))
        }
        XCTAssertEqual(editor.image, original)
        XCTAssertFalse(editor.dirty)
    }

    @MainActor func testEightExternalHandlesResizeRectangularAndFreeSelectionsAtBothZoomLimits() async throws {
        let editor = Editor()
        var original = Bitmap(width: 80, height: 80)
        original.rectangle(.init(5, 5), .init(35, 35), color: 0xff000000, fill: 0xff000000)
        editor.reset(original)
        let paper = Paper(editor)
        let window = window(for: paper)
        defer { window.close() }

        func drag(_ x: Int, _ y: Int, to u: Int, _ v: Int) throws {
            func event(_ type: NSEvent.EventType, _ x: Int, _ y: Int) throws -> NSEvent {
                let p = NSPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)
                return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: paper.convert(p, to: nil),
                    modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
            }
            paper.mouseDown(with: try event(.leftMouseDown, x, y))
            paper.mouseDragged(with: try event(.leftMouseDragged, u, v))
            paper.mouseUp(with: try event(.leftMouseUp, u, v))
        }

        for zoom in [1, 8] {
            editor.zoom = zoom
            paper.setFrameSize(NSSize(width: 80 * zoom, height: 80 * zoom))
            // A 31 × 31 selection starts at (5,5). At 1× the lower-right
            // handle moves from (37,37) to (69,69), making a 64 × 64 selection.
            let positions = [5 * zoom - 2, 41 * zoom / 2, 36 * zoom + 1]
            let targets = [1 * zoom, 52 * zoom, 69 * zoom]
            let sizes = [35, 31, 64]
            for tool in [Tool.select, .lasso] {
                for column in 0...2 {
                    for row in 0...2 where column != 1 || row != 1 {
                        editor.choose(tool)
                        if tool == .select {
                            editor.stroke(from: .init(5, 5), to: .init(35, 35))
                        } else {
                            editor.down(.init(5, 5), right: false, option: false, clicks: 1)
                            editor.drag(.init(36, 5), shift: false)
                            editor.up(.init(36, 36), shift: false)
                        }
                        try drag(positions[column], positions[row], to: targets[column], targets[row])
                        let selection = try XCTUnwrap(editor.selection)
                        XCTAssertEqual(selection.bounds, CGRect(x: column == 0 ? 1 : 5, y: row == 0 ? 1 : 5,
                                                               width: sizes[column], height: sizes[row]))
                        XCTAssertEqual(selection.hasMask, tool == .lasso)
                        XCTAssertEqual(editor.past, [original])
                        editor.undo()
                        XCTAssertEqual(editor.image, original)
                    }
                }
            }

            // Grabbing the last pixel of a narrow selection must still move it.
            editor.choose(.select)
            editor.stroke(from: .init(5, 5), to: .init(5, 6))
            try drag(6 * zoom - 1, 7 * zoom - 1, to: 10 * zoom - 1, 9 * zoom - 1)
            XCTAssertEqual(editor.selection?.bounds, CGRect(x: 9, y: 7, width: 1, height: 2))
            editor.undo()
        }
    }

    @MainActor func testLassoTracksThePointerAndOutlinesOnlySelectedPixels() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        let original = Bitmap(width: 12, height: 8, color: 0xff5588aa)
        editor.reset(original)
        editor.choose(.lasso)
        let paper = Paper(editor)
        let plain = try raster(paper, zoom: 8, grid: false)
        editor.down(.init(1, 1), right: false, option: false, clicks: 1)
        editor.drag(.init(8, 1), shift: false)
        editor.drag(.init(8, 6), shift: false)
        let open = try raster(paper, zoom: 8, grid: false)
        // The live path is an open L. There is no bottom or left edge.
        func changed(_ data: Data, x: Range<Int>, y: Range<Int>) -> Bool {
            y.contains { row in
                let range = ((row * 96 + x.lowerBound) * 4)..<((row * 96 + x.upperBound) * 4)
                return data[range] != plain[range]
            }
        }
        XCTAssertTrue(changed(open, x: 24..<56, y: 8..<16))
        XCTAssertFalse(changed(open, x: 24..<56, y: 48..<56))
        XCTAssertFalse(changed(open, x: 8..<16, y: 20..<44))
        let area = editor.marquee
        XCTAssertFalse(paper.refresh())
        editor.drag(.init(6, 6), shift: false)
        XCTAssertEqual(editor.marquee, area)
        XCTAssertTrue(paper.refresh(), "The pointer moved inside unchanged bounds")
        XCTAssertNotEqual(try raster(paper, zoom: 8, grid: false), open)
        editor.drag(.init(6, 3), shift: false)
        editor.up(.init(1, 3), shift: false)
        let closed = try raster(paper, zoom: 8, grid: false)
        XCTAssertTrue(changed(closed, x: 46..<51, y: 34..<50))
        XCTAssertFalse(changed(closed, x: 8..<44, y: 34..<48))
        // Only the external handle occupies the band below the empty notch.
        XCTAssertFalse(changed(closed, x: 8..<34, y: 48..<56))
        XCTAssertTrue(changed(closed, x: 34..<38, y: 48..<52))
        XCTAssertFalse(changed(closed, x: 38..<44, y: 48..<56))
        XCTAssertTrue(changed(closed, x: 8..<12, y: 16..<30))
        for zoom in [1, 2, 4, 6, 8] {
            let full = try raster(paper, zoom: zoom, grid: false)
            let tiled = try raster(paper, zoom: zoom, grid: false, tiled: true)
            XCTAssertEqual(full, tiled, "Selection changed on a partial redraw at \(zoom)×")
        }
        editor.finish()
        XCTAssertEqual(try raster(paper, zoom: 8, grid: false), plain)
        XCTAssertEqual(editor.image, original)
        XCTAssertFalse(editor.dirty)
    }

    @MainActor func testWindowCloseVetoAndSinglePromptDuringTermination() async throws {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        let editor = delegate.editor
        let window = delegate.window
        defer { window.delegate = nil; window.close() }
        XCTAssertTrue(delegate.window === window)
        XCTAssertTrue(window.delegate === delegate)
        XCTAssertTrue(delegate.applicationShouldTerminateAfterLastWindowClosed(app))
        editor.dialog = .text
        XCTAssertFalse(delegate.windowShouldClose(window))
        XCTAssertEqual(delegate.applicationShouldTerminate(app), .terminateCancel)
        editor.dialog = nil
        editor.click(5, 6)
        let edited = editor.image
        var choices: [String] = []
        editor.files.confirmChanges = { name in choices.append(name); return .cancel }
        XCTAssertFalse(delegate.windowShouldClose(window))
        XCTAssertTrue(editor.image == edited && editor.dirty)
        XCTAssertEqual(editor.past.count, 1)
        XCTAssertEqual(delegate.applicationShouldTerminate(app), .terminateCancel)
        editor.files.confirmChanges = { name in choices.append(name); return .discard }
        XCTAssertTrue(delegate.windowShouldClose(window))
        XCTAssertFalse(editor.dirty)
        XCTAssertEqual(delegate.applicationShouldTerminate(app), .terminateNow)
        XCTAssertEqual(choices, ["Untitled", "Untitled", "Untitled"])
    }

    @MainActor func testSelectionMenuOpensOnSecondaryReleaseAndTargetsOnlySelectedPixels() async throws {
        let editor = Editor()
        let black = Bitmap(width: 64, height: 64, color: 0xff000000)
        let paper = Paper(editor)
        let window = window(for: paper)
        defer { window.close() }
        let services = NSApp.servicesMenu, windows = NSApp.windowsMenu
        var menus: [NSMenu] = []
        paper.presentSelectionMenu = { menu, _, _ in menus.append(menu) }
        func event(_ type: NSEvent.EventType, _ x: Int, _ y: Int,
                   _ flags: NSEvent.ModifierFlags = []) throws -> NSEvent {
            let location = paper.convert(NSPoint(x: x, y: y), to: nil)
            return try XCTUnwrap(NSEvent.mouseEvent(with: type, location: location, modifierFlags: flags,
                timestamp: 0, windowNumber: window.windowNumber, context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
        }

        for tool in [Tool.select, .lasso] {
            menus.removeAll()
            editor.reset(black)
            editor.choose(tool)
            // A second button cancels the drag without requesting a menu.
            paper.mouseDown(with: try event(.leftMouseDown, 10, 10))
            paper.mouseDragged(with: try event(.leftMouseDragged, 40, 10))
            paper.rightMouseDown(with: try event(.rightMouseDown, 40, 40))
            paper.rightMouseUp(with: try event(.rightMouseUp, 40, 40))
            paper.mouseUp(with: try event(.leftMouseUp, 40, 40))
            XCTAssertTrue(menus.isEmpty)
            XCTAssertNil(editor.marquee)
            XCTAssertNil(editor.selection)

            paper.rightMouseDown(with: try event(.rightMouseDown, 10, 10))
            paper.rightMouseDragged(with: try event(.rightMouseDragged, 40, 10))
            XCTAssertTrue(menus.isEmpty)
            paper.rightMouseUp(with: try event(.rightMouseUp, 40, 40))
            XCTAssertEqual(menus.count, 1)
            let selected = try XCTUnwrap(editor.selection)
            let size = tool == .select ? 31 : 30
            XCTAssertEqual(selected.bounds, CGRect(x: 10, y: 10, width: size, height: size))
            let menu = try XCTUnwrap(menus.first)
            menu.update()
            XCTAssertEqual(menu.items.map { $0.isSeparatorItem ? "-" : $0.title }, [
                "Cut", "Copy", "Paste", "Clear Selection", "Select All", "-", "Copy To…", "Paste From…", "-",
                "Flip Horizontal", "Flip Vertical", "Rotate", "Stretch and Skew…", "Invert Colors"
            ])
            XCTAssertEqual(menu.item(withTitle: "Rotate")?.submenu?.numberOfItems, 3)
            XCTAssertTrue(NSApp.servicesMenu === services && NSApp.windowsMenu === windows)

            // Control-click is a secondary click even when Control is released first.
            paper.mouseDown(with: try event(.leftMouseDown, 24, 16, .control))
            paper.mouseUp(with: try event(.leftMouseUp, 24, 16))
            XCTAssertEqual(menus.count, 2)
            XCTAssertEqual(editor.selection?.content, selected.content)
            XCTAssertEqual(editor.selection?.origin, selected.origin)
            XCTAssertEqual(editor.image, black)
            XCTAssertFalse(editor.canUndo)

            let invert = try XCTUnwrap(menu.item(withTitle: "Invert Colors"))
            XCTAssertTrue(invert.isEnabled)
            menu.performActionForItem(at: menu.index(of: invert))
            XCTAssertEqual(editor.image[24, 16], 0xffffffff)
            XCTAssertEqual(editor.image[16, 24], tool == .select ? 0xffffffff : 0xff000000)
            XCTAssertEqual(editor.image[41, 41], 0xff000000)
            editor.undo()
            XCTAssertEqual(editor.image, black)
            menu.update()
            XCTAssertFalse(invert.isEnabled)
            XCTAssertFalse(try XCTUnwrap(menu.item(withTitle: "Cut")).isEnabled)
        }
    }

    @MainActor func testLiveMenuActionsAndValidationTrackEditorChanges() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        let initial = Bitmap(width: 8, height: 6)
        editor.reset(initial, url: FileManager.default.temporaryDirectory.appendingPathComponent("menu-test.bmp"))
        let bar = PaintMenu.make(for: editor)
        func item(_ group: String, _ label: String) throws -> NSMenuItem {
            let menu = try XCTUnwrap(bar.item(withTitle: group)?.submenu)
            menu.update()
            return try XCTUnwrap(menu.item(withTitle: label))
        }
        func invoke(_ group: String, _ label: String) throws {
            let action = try item(group, label)
            let menu = try XCTUnwrap(action.menu)
            XCTAssertTrue(action.isEnabled, label)
            menu.performActionForItem(at: menu.index(of: action))
        }
        XCTAssertFalse(try item("Edit", "Undo").isEnabled)
        XCTAssertEqual(try item("Edit", "Undo").keyEquivalent, "z")
        let file = try XCTUnwrap(bar.item(withTitle: "File")?.submenu)
        XCTAssertFalse(file.items.contains { $0.title.localizedCaseInsensitiveContains("wallpaper") })
        XCTAssertTrue(try item("File", "Print Preview…").isEnabled)
        try invoke("File", "Open…")
        XCTAssertTrue(editor.isImporting)
        XCTAssertFalse(try item("Edit", "Paste From…").isEnabled)
        XCTAssertFalse(try item("Colors", "Save Colors…").isEnabled)
        editor.isImporting = false
        try invoke("Colors", "Save Colors…")
        XCTAssertTrue(editor.isExportingPalette)
        XCTAssertFalse(try item("File", "Open…").isEnabled)
        editor.isExportingPalette = false
        try invoke("Image", "Invert Colors")
        XCTAssertTrue(editor.dirty)
        try invoke("Edit", "Undo")
        XCTAssertEqual(editor.image, initial)
        XCTAssertTrue(try item("Edit", "Redo").isEnabled)
        XCTAssertFalse(try item("Edit", "Copy").isEnabled)
        try invoke("Edit", "Select All")
        for label in ["Cut", "Copy", "Clear Selection", "Copy To…"] {
            XCTAssertTrue(try item("Edit", label).isEnabled, label)
        }
        XCTAssertFalse(try item("Image", "Clear Image").isEnabled)
        XCTAssertFalse(try item("View", "Show Grid").isEnabled)
        try invoke("View", "Zoom In")
        XCTAssertTrue(try item("View", "Thumbnail").isEnabled)
        try invoke("View", "Zoom In")
        try invoke("View", "Show Grid")
        XCTAssertEqual(try item("View", "Show Grid").state, .on)
        try invoke("View", "View Bitmap")
        XCTAssertTrue(editor.bitmapVisible)
        try invoke("View", "View Bitmap")
        try invoke("Image", "Attributes…")
        XCTAssertEqual(editor.dialog, .attributes)
        XCTAssertFalse(try item("File", "New").isEnabled)
        editor.dialog = nil
        editor.setAttributes(width: 8, height: 6, monochrome: true)
        XCTAssertFalse(try item("Colors", "Edit Colors…").isEnabled)
        XCTAssertFalse(try item("Colors", "Load Colors…").isEnabled)
        XCTAssertTrue(try item("Colors", "Save Colors…").isEnabled)
    }
}

// Deliver events only to the offscreen paper. AppKit forwards them to its scroll view.
private final class TrackpadEvent: NSEvent {
    var kind: NSEvent.EventType = .magnify
    var position = NSPoint.zero
    var amount: CGFloat = 0
    var gesturePhase: NSEvent.Phase = []
    var momentum: NSEvent.Phase = []

    override var type: NSEvent.EventType { kind }
    override var locationInWindow: NSPoint { position }
    override var magnification: CGFloat { amount }
    override var phase: NSEvent.Phase { gesturePhase }
    override var momentumPhase: NSEvent.Phase { momentum }
    override var hasPreciseScrollingDeltas: Bool { true }
    override var isDirectionInvertedFromDevice: Bool { false }
    override var scrollingDeltaY: CGFloat { amount }
    override var modifierFlags: NSEvent.ModifierFlags {
        kind == .scrollWheel && momentum.isEmpty ? .command : []
    }
}

extension ViewTests {
    @MainActor func testTrackpadResponderReplay() async throws {
        try replayTrackpad(legacy: false)
    }

    @MainActor func testLegacyTrackpadResponderReplay() async throws {
        try replayTrackpad(legacy: true)
    }

    @MainActor private func replayTrackpad(legacy: Bool) throws {
        _ = NSApplication.shared
        let editor = Editor()
        editor.legacyMode = legacy
        let original = editor.image
        editor.click(207, 131)
        editor.selectAll()
        let edited = editor.image, revision = editor.revision, bounds = editor.selection?.bounds
        let host = NSHostingView(rootView: PixelCanvas(editor: editor))
        host.setFrameSize(NSSize(width: 300, height: 240))
        let window = window(for: host)
        defer { window.close() }
        let paper = try XCTUnwrap(findPaper(in: host))
        let scroll = try XCTUnwrap(paper.enclosingScrollView as? CanvasScrollView)
        XCTAssertTrue(!window.isVisible && editor.dirty && edited != original && bounds != nil && editor.past.count == 1)

        paper.scroll(NSPoint(x: 125, y: 80))
        let anchor = NSPoint(x: 207, y: 131)
        var pointer = paper.convert(anchor, to: nil)
        XCTAssertTrue(paper.visibleRect.contains(anchor))
        XCTAssertTrue(host.hitTest(host.superview?.convert(pointer, from: nil) ?? pointer) === paper)

        var checkAnchor = true
        func send(_ phase: NSEvent.Phase, _ amount: CGFloat, _ level: Int,
                  kind: NSEvent.EventType = .magnify, momentum: NSEvent.Phase = [], line: UInt = #line) {
            let event = TrackpadEvent()
            event.position = pointer
            event.kind = kind
            event.gesturePhase = phase
            event.amount = amount
            event.momentum = momentum
            if kind == .magnify { paper.magnify(with: event) }
            else { paper.scrollWheel(with: event) }
            host.layoutSubtreeIfNeeded()
            XCTAssertEqual(editor.zoom, level, line: line)
            let size = NSSize(width: original.width * level, height: original.height * level)
            XCTAssertEqual(paper.frame.size, size, line: line)
            XCTAssertTrue(scroll.magnification == 1 && editor.zoomAnchor == nil, line: line)
            if checkAnchor {
                let p = paper.convert(pointer, from: nil)
                let drift = max(abs(p.x / CGFloat(level) - anchor.x), abs(p.y / CGFloat(level) - anchor.y))
                XCTAssertLessThanOrEqual(drift, 1, line: line)
            }
        }

        // Accumulate small movements, reach both limits and reverse direction.
        send(.began, 0, 1)
        for level in [1, 1, 1, 2] { send(.changed, 0.05, level) }
        for level in [4, 6, 8, 8] { send(.changed, 0.19, level) }
        send(.ended, 0, 8)
        send(.began, 0, 8)
        for level in [6, 4, 2, 1, 1] { send(.changed, -0.19, level) }
        send(.ended, 0, 1)

        // Cancellation and lifting fingers discard any partial step.
        send(.began, 0.14, 1)
        send(.cancelled, 0.8, 1)
        send(.began, 0.06, 1)
        send(.ended, 0.9, 1)
        send(.began, 0.20, 2)
        send(.changed, 0.15, 2)
        send(.changed, -0.20, 1)
        send(.ended, 0, 1)
        send(.began, 0.40, 4)
        send(.changed, 0.90, 8)
        send(.changed, -0.90, 1)
        send(.ended, 0, 1)

        // Release Command before momentum arrives. It must neither zoom nor pan.
        send(.began, 12, 1, kind: .scrollWheel)
        send(.changed, 24, 2, kind: .scrollWheel)
        send(.ended, 0, 2, kind: .scrollWheel)
        let beforeMomentum = paper.visibleRect
        send([], -80, 2, kind: .scrollWheel, momentum: .began)
        send([], -80, 2, kind: .scrollWheel, momentum: .ended)
        XCTAssertEqual(paper.visibleRect, beforeMomentum)
        send(.began, -16, 2, kind: .scrollWheel)
        send(.changed, -16, 1, kind: .scrollWheel)
        send(.ended, 0, 1, kind: .scrollWheel)

        // Panning changes the anchor. At the corner, the viewport must stay on the paper.
        checkAnchor = false
        paper.scroll(NSPoint(x: 125, y: 80))
        let beforePan = paper.visibleRect.origin
        try panPaper(paper)
        XCTAssertTrue(paper.visibleRect.origin != beforePan && editor.zoom == 1)
        send(.began, 1.0, 8)
        send(.ended, 0, 8)
        paper.scroll(NSPoint(x: paper.bounds.maxX - 1, y: paper.bounds.maxY - 1))
        let corner = NSPoint(x: paper.visibleRect.maxX - 25, y: paper.visibleRect.maxY - 25)
        pointer = paper.convert(corner, to: nil)
        send(.began, 0.50, 8)
        send(.changed, -0.9, 1)
        send(.ended, 0, 1)
        let visible = paper.visibleRect
        XCTAssertTrue(abs(visible.maxX - paper.bounds.maxX) <= 1 && abs(visible.maxY - paper.bounds.maxY) <= 1)

        XCTAssertTrue(editor.image == edited && editor.revision == revision && editor.dirty)
        XCTAssertTrue(editor.selection?.bounds == bounds && editor.selection?.content == edited && editor.tool == .select)
        XCTAssertTrue(editor.past.count == 1 && !editor.canRedo)
        editor.undo()
        XCTAssertTrue(editor.image == original && !editor.dirty && editor.canRedo)
        editor.redo()
        XCTAssertTrue(editor.image == edited && editor.dirty && editor.canUndo && !editor.canRedo)
    }

    @MainActor private func panPaper(_ paper: Paper) throws {
        let raw = try XCTUnwrap(CGEvent(scrollWheelEvent2Source: nil, units: .pixel,
                                       wheelCount: 2, wheel1: -44, wheel2: -32, wheel3: 0))
        raw.flags = []
        paper.scrollWheel(with: try XCTUnwrap(NSEvent(cgEvent: raw)))
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.30))
    }
}

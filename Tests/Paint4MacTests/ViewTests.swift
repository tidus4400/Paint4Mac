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

    @MainActor func testGridAndSelectionAreDisplayOnly() async throws {
        _ = NSApplication.shared
        let editor = Editor()
        editor.reset(Bitmap(width: 12, height: 8))
        let paper = Paper(editor)
        let original = editor.image
        func raster(_ zoom: Int, grid: Bool, tiled: Bool = false) throws -> Data {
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
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
            if tiled {
                for tile in [CGRect(x: 0, y: 0, width: 13, height: height),
                             CGRect(x: 13, y: 0, width: width - 13, height: height)] {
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
        XCTAssertEqual(try raster(2, grid: false), try raster(2, grid: true))
        let plain = try raster(4, grid: false)
        XCTAssertNotEqual(plain, try raster(4, grid: true))
        editor.marquee = CGRect(x: 1, y: 1, width: 5, height: 3)
        XCTAssertNotEqual(plain, try raster(4, grid: false))
        for zoom in [4, 6, 8] {
            XCTAssertEqual(try raster(zoom, grid: true), try raster(zoom, grid: true, tiled: true))
        }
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

import SwiftUI

/// The app owns exactly one window. SwiftUI owns its contents, including sheets.
/// Opening from Finder and launching from the Dock use the same editor.
@main
enum PaintLaunch {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let editor = Editor()
    private var opening = false
    private let preferences: UserDefaults

    init(preferences: UserDefaults = .standard) {
        self.preferences = preferences
        super.init()
        editor.legacyMode = preferences.bool(forKey: "legacyMode")
    }

    private(set) lazy var window: NSWindow = {
        // SwiftUI owns the hosting view's subviews and can remove a popup on
        // redraw. Place the workspace and temporary menus beside each other.
        let controller = NSViewController()
        controller.view = NSView(frame: NSRect(x: 0, y: 0, width: 920, height: 655))
        controller.view.wantsLayer = true
        let workspace = NSHostingController(rootView: Workspace(editor: editor))
        controller.addChild(workspace)
        workspace.view.frame = controller.view.bounds
        workspace.view.autoresizingMask = [.width, .height]
        controller.view.addSubview(workspace.view)
        let window = PaintWindow(contentViewController: controller)
        // The text box border and grips share one canvas tracking area.
        // Deliver movement between them while the text view keeps focus.
        window.acceptsMouseMovedEvents = true
        window.setLegacyMode(editor.legacyMode)
        window.setContentSize(NSSize(width: 920, height: 655))
        window.title = editor.title
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.center()
        editor.modeChanged = { [weak window, preferences] legacy in
            preferences.set(legacy, forKey: "legacyMode")
            window?.setLegacyMode(legacy)
        }
        return window
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = PaintMenu.make(for: editor)
        showEditor()
    }

    private func showEditor() {
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
        editor.requestFocus?()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showEditor()
        return true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        showEditor()
        openDocuments(urls)
    }

    func openDocuments(_ urls: [URL]) {
        guard !opening else { return }
        opening = true
        defer { opening = false }
        for url in urls {
            if !editor.openExternal(url) { break }
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard editor.mayDiscard() else { return false }
        // Closing the last window also triggers applicationShouldTerminate.
        editor.saved = editor.image
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        editor.mayDiscard() ? .terminateNow : .terminateCancel
    }
}

/// Keep the same hosting controller and first responder when changing the window frame.
final class PaintWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    func setLegacyMode(_ legacy: Bool) {
        let previous = frame
        let responder = firstResponder
        if legacy { styleMask.remove(.titled) }
        else { styleMask.insert(.titled) }
        contentMinSize = Workspace.minimumSize(legacy: legacy)
        if !styleMask.contains(.fullScreen) {
            let minimum = frameRect(forContentRect: NSRect(origin: .zero, size: contentMinSize)).size
            let size = NSSize(width: max(previous.width, minimum.width), height: max(previous.height, minimum.height))
            let rect = NSRect(origin: NSPoint(x: previous.minX, y: previous.maxY - size.height), size: size)
            setFrame(constrainFrameRect(rect, to: screen), display: true)
        }
        if let responder { makeFirstResponder(responder) }
    }

    // A borderless window has no standard buttons for AppKit to press.
    override func performClose(_ sender: Any?) {
        if styleMask.contains(.titled) { super.performClose(sender) }
        else if delegate?.windowShouldClose?(self) != false { close() }
    }

    override func performMiniaturize(_ sender: Any?) {
        if styleMask.contains(.titled) { super.performMiniaturize(sender) }
        else { miniaturize(sender) }
    }

    override func performZoom(_ sender: Any?) {
        if styleMask.contains(.titled) { super.performZoom(sender) }
        else { zoom(sender) }
    }
}

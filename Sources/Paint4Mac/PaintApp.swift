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
    private(set) lazy var window: NSWindow = {
        let controller = NSHostingController(rootView: Workspace(editor: editor))
        let window = NSWindow(contentViewController: controller)
        window.setContentSize(NSSize(width: 920, height: 655))
        window.contentMinSize = NSSize(width: 790, height: 545)
        window.title = editor.title
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.center()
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

import SwiftUI
import Combine
import PaintCore

@main
enum PaintLaunch {
    @MainActor static func main() {
        if #available(macOS 13, *) { PaintApp.main() }
        else { LegacyPaintApp.main() }
    }
}

@available(macOS 13, *)
struct PaintApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        // A unique scene also creates the first window on a cold file open.
        Window("Paint4Mac", id: "drawing") {
            Workspace(editor: delegate.editor)
                .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
                .onOpenURL { delegate.editor.openExternal($0) }
        }
        .commands { PaintCommands(editor: delegate.editor) }
    }
}

struct LegacyPaintApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup { Workspace(editor: delegate.editor) }
            .commands { PaintCommands(editor: delegate.editor) }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    let editor = Editor()
    // Older SwiftUI versions refresh app-level menu commands only when
    // the containing scene observes the change.
    var objectWillChange: ObservableObjectPublisher { editor.objectWillChange }

    // Big Sur's WindowGroup creates a scene per Open Documents event, even
    // with an existing handler. Route the native event to our one editor.
    func applicationWillFinishLaunching(_ notification: Notification) {
        if #available(macOS 13, *) { return }
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(openDocuments(_:reply:)),
            forEventClass: AEEventClass(kCoreEventClass), andEventID: AEEventID(kAEOpenDocuments))
    }

    private var opening = false
    @objc func openDocuments(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard !opening, let items = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject)),
              items.numberOfItems > 0 else { return }
        opening = true
        defer { opening = false }
        for index in 1...items.numberOfItems {
            guard let url = items.atIndex(index)?.fileURLValue else { continue }
            if !editor.openExternal(url) { break }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        editor.mayDiscard() ? .terminateNow : .terminateCancel
    }
}

struct PaintCommands: Commands {
    @ObservedObject var editor: Editor

    private var activeText: NSTextView? { NSApp.keyWindow?.firstResponder as? NSTextView }

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New") { editor.newImage() }.keyboardShortcut("n")
            Button("Open…") { editor.open() }.keyboardShortcut("o")
        }
        CommandGroup(replacing: .saveItem) {
            Button("Save") { editor.save() }.keyboardShortcut("s")
            Button("Save As…") { editor.save(as: true) }.keyboardShortcut("s", modifiers: [.command, .shift])
        }
        CommandGroup(after: .saveItem) {
            Button("Close") { NSApp.terminate(nil) }.keyboardShortcut("w").disabled(editor.dialog != nil)
        }
        CommandGroup(replacing: .printItem) {
            Button("Set as Wallpaper (Centered)") { editor.setWallpaper(tiled: false) }
                .disabled(!editor.canSetWallpaper)
            Button("Set as Wallpaper (Tiled)") { editor.setWallpaper(tiled: true) }
                .disabled(!editor.canSetWallpaper)
            Divider()
            Button("Print Preview…") { editor.printImage(preview: true) }
            Button("Page Setup…") { NSPageLayout().runModal(with: .shared) }.keyboardShortcut("p", modifiers: [.command, .shift])
            Button("Print…") { editor.printImage() }.keyboardShortcut("p")
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") {
                if let text = activeText { text.undoManager?.undo() } else { editor.undo() }
            }.keyboardShortcut("z").disabled(editor.dialog == nil && !editor.canUndo)
            Button("Redo") {
                if let text = activeText { text.undoManager?.redo() } else { editor.redo() }
            }.keyboardShortcut("z", modifiers: [.command, .shift]).disabled(editor.dialog == nil && !editor.canRedo)
        }
        CommandGroup(replacing: .pasteboard) {
            Button("Cut") {
                if let text = activeText { text.cut(nil) } else { editor.copy(cut: true) }
            }.keyboardShortcut("x").disabled(editor.dialog == nil && editor.selection == nil)
            Button("Copy") {
                if let text = activeText { text.copy(nil) } else { editor.copy() }
            }.keyboardShortcut("c").disabled(editor.dialog == nil && editor.selection == nil)
            Button("Paste") {
                if let text = activeText { text.paste(nil) } else { editor.paste() }
            }.keyboardShortcut("v")
            Button("Clear Selection") { editor.clear() }.disabled(editor.selection == nil)
            Button("Select All") {
                if let text = activeText { text.selectAll(nil) } else { editor.selectAll() }
            }.keyboardShortcut("a")
            Divider()
            Button("Copy To…") { editor.save(as: true, selectionOnly: true) }.disabled(editor.selection == nil)
            Button("Paste From…") { editor.open(paste: true) }
        }
        CommandGroup(after: .toolbar) {
            Toggle("Toolbox", isOn: $editor.toolboxVisible)
            Toggle("Color Box", isOn: $editor.colorsVisible)
            Toggle("Status Bar", isOn: $editor.statusVisible)
            Toggle("Text Toolbar", isOn: $editor.textToolbarVisible)
            Divider()
            Button("Zoom In") { editor.changeZoom(1) }.keyboardShortcut("=").disabled(editor.zoom == 8)
            Button("Zoom Out") { editor.changeZoom(-1) }.keyboardShortcut("-").disabled(editor.zoom == 1)
            Button("Actual Size") { editor.zoom = 1 }.keyboardShortcut("0")
            Toggle("Show Grid", isOn: $editor.grid).keyboardShortcut("g").disabled(editor.zoom < 4)
            Toggle("Thumbnail", isOn: $editor.thumbnailVisible).disabled(editor.zoom == 1)
            Toggle("View Bitmap", isOn: $editor.bitmapVisible).keyboardShortcut("f")
        }
        CommandMenu("Image") {
            Button("Flip Horizontal") { editor.transform { $0.flipped(horizontal: true) } }
            Button("Flip Vertical") { editor.transform { $0.flipped(horizontal: false) } }
            Menu("Rotate") {
                ForEach(1...3, id: \.self) { step in
                    Button("\(90 * step)° Clockwise") { editor.transform { $0.rotated(quarterTurns: step) } }
                }
            }
            Button("Stretch and Skew…") { editor.dialog = .transform }
            Button("Invert Colors") {
                editor.transform { source in
                    var result = source
                    result.invert()
                    return result
                }
            }.keyboardShortcut("i")
            Divider()
            Button("Attributes…") { editor.dialog = .attributes }.keyboardShortcut("e")
            Button("Clear Image") { editor.clear() }.disabled(editor.selection != nil)
            Toggle("Draw Opaque", isOn: $editor.opaque)
        }
        CommandMenu("Colors") {
            Button("Edit Colors…") {
                editor.colorIndex = editor.palette.firstIndex(of: editor.foreground) ?? 0
                editor.dialog = .swatch
            }.disabled(editor.monochrome)
            Button("Load Colors…") { editor.loadPalette() }.disabled(editor.monochrome)
            Button("Save Colors…") { editor.savePalette() }
        }
    }
}

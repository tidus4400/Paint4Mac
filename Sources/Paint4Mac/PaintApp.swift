import SwiftUI
import PaintCore

@main
struct PaintApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        WindowGroup {
            Workspace(editor: delegate.editor)
                .onOpenURL { delegate.editor.open($0) }
        }
        .commands { PaintCommands(editor: delegate.editor) }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let editor = Editor()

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
            Button("Page Setup…") { NSPageLayout().runModal() }.keyboardShortcut("p", modifiers: [.command, .shift])
            Button("Print…") { editor.printImage() }.keyboardShortcut("p")
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") {
                if let text = activeText { text.undoManager?.undo() } else { editor.undo() }
            }.keyboardShortcut("z").disabled(editor.dialog == nil && editor.past.isEmpty)
            Button("Redo") {
                if let text = activeText { text.undoManager?.redo() } else { editor.redo() }
            }.keyboardShortcut("z", modifiers: [.command, .shift]).disabled(editor.dialog == nil && editor.future.isEmpty)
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
            Divider()
            Button("Zoom In") { editor.changeZoom(1) }.keyboardShortcut("=").disabled(editor.zoom == 8)
            Button("Zoom Out") { editor.changeZoom(-1) }.keyboardShortcut("-").disabled(editor.zoom == 1)
            Button("Actual Size") { editor.zoom = 1 }.keyboardShortcut("0")
            Toggle("Show Grid", isOn: $editor.grid).keyboardShortcut("g").disabled(editor.zoom < 4)
            Toggle("Thumbnail", isOn: $editor.thumbnailVisible).disabled(editor.zoom == 1)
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
    }
}

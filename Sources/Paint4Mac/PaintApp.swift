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
        if editor.mayDiscard() { return .terminateNow }
        if !sender.windows.contains(where: { $0.isVisible && $0.canBecomeMain }) {
            sender.sendAction(#selector(NSDocumentController.newDocument(_:)), to: nil, from: nil)
        }
        return .terminateCancel
    }
}

struct PaintCommands: Commands {
    @ObservedObject var editor: Editor

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New") { editor.newImage() }.keyboardShortcut("n")
            Button("Open…") { editor.open() }.keyboardShortcut("o")
        }
        CommandGroup(replacing: .saveItem) {
            Button("Save") { editor.save() }.keyboardShortcut("s")
            Button("Save As…") { editor.save(as: true) }.keyboardShortcut("s", modifiers: [.command, .shift])
        }
        CommandGroup(replacing: .printItem) {
            Button("Page Setup…") { NSPageLayout().runModal() }.keyboardShortcut("p", modifiers: [.command, .shift])
            Button("Print…") { editor.printImage() }.keyboardShortcut("p")
        }
        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { editor.undo() }.keyboardShortcut("z").disabled(editor.past.isEmpty)
            Button("Redo") { editor.redo() }.keyboardShortcut("z", modifiers: [.command, .shift]).disabled(editor.future.isEmpty)
        }
        CommandGroup(replacing: .pasteboard) {
            Button("Cut") { editor.copy(cut: true) }.keyboardShortcut("x").disabled(editor.selection == nil)
            Button("Copy") { editor.copy() }.keyboardShortcut("c").disabled(editor.selection == nil)
            Button("Paste") { editor.paste() }.keyboardShortcut("v")
            Button("Clear Selection") { editor.clear() }.disabled(editor.selection == nil)
            Button("Select All") { editor.selectAll() }.keyboardShortcut("a")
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

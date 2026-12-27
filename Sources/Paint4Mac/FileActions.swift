import SwiftUI
import UniformTypeIdentifiers
import PaintCore

/// Keep the choice local to one save panel until the user accepts it.
final class BMPDepthSelection: ObservableObject {
    @Published var depth: BMPDepth

    init(_ depth: BMPDepth) { self.depth = depth }
}

struct BMPDepthPicker: View {
    @ObservedObject var selection: BMPDepthSelection

    var body: some View {
        Picker("BMP color depth", selection: $selection.depth) {
            Text("BMP • Monochrome").tag(BMPDepth.monochrome)
            Text("BMP • 16 colors").tag(BMPDepth.sixteen)
            Text("BMP • 256 colors").tag(BMPDepth.indexed)
            Text("BMP • 24-bit color").tag(BMPDepth.trueColor)
        }
        .labelsHidden()
        .frame(width: 265, height: 28)
    }
}

/// Closing, quitting and batch opens need a synchronous Save / Discard / Cancel
/// result, including any follow-up Save As and palette conversion prompts.
struct FileActions {
    enum Decision { case save, discard, cancel }

    var startAccess: (URL) -> Bool = { $0.startAccessingSecurityScopedResource() }
    var stopAccess: (URL) -> Void = { $0.stopAccessingSecurityScopedResource() }

    // Finder and ordinary local URLs can already be accessible without a scope.
    func withFileAccess(to file: URL, _ operation: () throws -> Void) rethrows {
        let scoped = startAccess(file)
        defer { if scoped { stopAccess(file) } }
        try operation()
    }

    var recordRecent: (URL) -> Void = { NSDocumentController.shared.noteNewRecentDocumentURL($0) }

    var confirmChanges: (String) -> Decision = { name in
        let alert = NSAlert()
        alert.messageText = "Save changes to “\(name)”?"
        alert.informativeText = "Closing without saving will discard your changes."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Don’t Save")
        switch alert.runModal() {
        case .alertFirstButtonReturn: return .save
        case .alertThirdButtonReturn: return .discard
        default: return .cancel
        }
    }

    // SwiftUI added custom file dialog labels and messages in macOS 14.
    var chooseLabeledSource: (ImportKind) -> URL? = { kind in
        let panel = NSOpenPanel()
        panel.allowedContentTypes = kind.types
        panel.prompt = kind.prompt
        if let message = kind.message { panel.message = message }
        return panel.runModal() == .OK ? panel.url : nil
    }

    var chooseDestination: (_ name: String, _ depth: BMPDepth) -> (URL, BMPDepth)? = { name, depth in
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.bmp, .png]
        panel.nameFieldStringValue = name
        panel.isExtensionHidden = false
        let selection = BMPDepthSelection(depth)
        let picker = NSHostingView(rootView: BMPDepthPicker(selection: selection))
        picker.setFrameSize(picker.fittingSize)
        panel.accessoryView = picker
        panel.message = "Use .bmp with the color depth below, or .png for lossless PNG."
        guard panel.runModal() == .OK else { return nil }
        guard let url = panel.url else { return nil }
        return (url, selection.depth)
    }

    var confirmPalette: () -> Bool = {
        let alert = NSAlert()
        alert.messageText = "Save with a limited palette?"
        alert.informativeText = "The saved file may use fewer colors than your drawing."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        return alert.runModal() == .alertFirstButtonReturn
    }
}

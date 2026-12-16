import AppKit
import UniformTypeIdentifiers
import PaintCore

/// The macOS interactions around document operations. Tests can supply choices
/// without opening modal panels or changing the user's list of recent files.
struct FileActions {
    enum Decision { case save, discard, cancel }
    enum PasteSize { case enlarge, keepSize, cancel }

    var recordRecent: (URL) -> Void = { NSDocumentController.shared.noteNewRecentDocumentURL($0) }

    var warn: (String) -> Void = { message in
        let alert = NSAlert()
        alert.messageText = message
        alert.runModal()
    }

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

    var confirmPasteSize: () -> PasteSize = {
        let alert = NSAlert()
        alert.messageText = "Enlarge the canvas to fit the image?"
        alert.informativeText = "Keeping the current size clips pixels outside the canvas."
        alert.addButton(withTitle: "Enlarge")
        alert.addButton(withTitle: "Keep Size")
        alert.addButton(withTitle: "Cancel")
        switch alert.runModal() {
        case .alertFirstButtonReturn: return .enlarge
        case .alertSecondButtonReturn: return .keepSize
        default: return .cancel
        }
    }

    var chooseSource: (_ paste: Bool) -> URL? = { paste in
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.bmp, .png] + [UTType(filenameExtension: "pcx")].compactMap { $0 }
        panel.prompt = paste ? "Insert" : "Open"
        return panel.runModal() == .OK ? panel.url : nil
    }

    var chooseDestination: (_ name: String, _ depth: BMPDepth) -> (URL, BMPDepth)? = { name, depth in
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.bmp, .png]
        panel.nameFieldStringValue = name
        panel.isExtensionHidden = false
        let picker = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 265, height: 28))
        picker.addItems(withTitles: ["BMP • Monochrome", "BMP • 16 colors", "BMP • 256 colors", "BMP • 24-bit color"])
        picker.selectItem(at: BMPDepth.allCases.firstIndex(of: depth) ?? 3)
        panel.accessoryView = picker
        panel.message = "Use .bmp with the color depth below, or .png for lossless PNG."
        guard panel.runModal() == .OK else { return nil }
        guard let url = panel.url else { return nil }
        return (url, BMPDepth.allCases[picker.indexOfSelectedItem])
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

import SwiftUI
import UniformTypeIdentifiers

struct EditorWarning: Identifiable {
    let id = UUID()
    let message: String
}

enum ImportKind {
    case open, paste, palette

    var types: [UTType] {
        switch self {
        case .open, .paste: return [.bmp, .png] + [UTType(filenameExtension: "pcx")].compactMap { $0 }
        case .palette: return PaletteFile.readableContentTypes
        }
    }

    var prompt: String { self == .paste ? "Insert" : "Open" }
    var message: String? { self == .palette ? "Load up to 28 colors from a Windows palette." : nil }
}

extension Editor {
    func requestImport(_ kind: ImportKind) {
        guard canPresent, kind != .palette || !monochrome else { return }
        if #unavailable(macOS 14), kind != .open {
            if let file = files.chooseLabeledSource(kind) { receive(.success(file), for: kind) }
            return
        }
        // SwiftUI resets isImporting before completion and on cancellation.
        // Keep the operation independent of that presentation flag.
        importKind = kind
        isImporting = true
    }

    func receive(_ result: Result<URL, Error>, for kind: ImportKind) {
        guard canPresent else { return }
        do {
            let file = try result.get()
            let scoped = file.startAccessingSecurityScopedResource()
            defer { if scoped { file.stopAccessingSecurityScopedResource() } }
            switch kind {
            case .open: open(file)
            case .paste: open(file, paste: true)
            case .palette: loadPalette(from: file)
            }
        } catch { warn(error.localizedDescription) }
    }
}

/// Keep both presenters attached to the workspace even when a toolbar is hidden.
struct FilePanels: ViewModifier {
    @ObservedObject var editor: Editor

    func body(content: Content) -> some View {
        importer(content, kind: editor.importKind)
            .fileExporter(isPresented: $editor.isExportingPalette,
                          document: PaletteFile(colors: editor.swatches),
                          contentType: PaletteFile.contentType,
                          defaultFilename: "Colors.pal") { result in
                if case .failure(let error) = result { editor.warn(error.localizedDescription) }
            }
    }

    @ViewBuilder private func importer(_ content: Content, kind: ImportKind) -> some View {
        let panel = content.fileImporter(isPresented: $editor.isImporting, allowedContentTypes: kind.types) {
            editor.receive($0, for: kind)
        }
        if #available(macOS 14, *) {
            panel.fileDialogConfirmationLabel(kind.prompt)
                .fileDialogMessage(kind.message.map { Text($0) })
        } else {
            panel
        }
    }
}

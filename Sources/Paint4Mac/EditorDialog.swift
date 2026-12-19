import SwiftUI

struct PasteSizeDialog: View {
    let editor: Editor

    var body: some View {
        if editor.legacyMode { LegacyPasteDialog(editor: editor) }
        else { macBody }
    }

    private var macBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Enlarge the canvas to fit the image?").font(.headline)
            Text("Keeping the current size clips pixels outside the canvas.")
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Keep Size") { editor.resolvePaste(.keepSize) }
                Spacer()
                Button("Cancel") { editor.resolvePaste(.cancel) }.keyboardShortcut(.cancelAction)
                Button("Enlarge") { editor.resolvePaste(.enlarge) }.keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 380)
    }
}

struct EditorDialog: View {
    @ObservedObject var editor: Editor
    @State private var draft: DialogDraft

    init(editor: Editor, dialog: Dialog) {
        self.editor = editor
        _draft = State(initialValue: DialogDraft(editor: editor, dialog: dialog))
    }

    private var dialog: Dialog { draft.dialog }
    private var input: DialogDraft.Input { draft.validate(in: editor) }

    var body: some View {
        if editor.legacyMode { LegacyEditorDialog(editor: editor, draft: $draft, previewFont: previewFont) }
        else { macBody }
    }

    private var macBody: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(dialog.rawValue).font(.headline)
            switch dialog {
            case .text: textFields
            case .attributes: canvasFields
            case .transform: transformFields
            case .swatch: colorFields
            }
            if let problem = input.problem {
                Text(problem).font(.callout).foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel") { editor.dialog = nil }
                    .keyboardShortcut(.cancelAction)
                Button(confirmTitle) { draft.apply(to: editor) }
                    .keyboardShortcut(dialog == .text ? KeyboardShortcut(.return, modifiers: .command) : .defaultAction)
                    .disabled(!input.canApply)
            }
        }
        .padding(20)
        .frame(width: dialog == .text ? 460 : 380)
    }

    private var confirmTitle: String {
        switch dialog {
        case .text: return "Insert"
        case .swatch: return "Use Color"
        default: return "Apply"
        }
    }

    private var textFields: some View {
        Group {
            TextEditor(text: $draft.text)
                .font(previewFont)
                .frame(height: 124)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary.opacity(0.35)))
                .accessibilityLabel("Text to insert")
            DisclosureGroup("Text Toolbar", isExpanded: $editor.textToolbarVisible) {
                HStack {
                    Picker("Font", selection: $draft.family) {
                        ForEach(NSFontManager.shared.availableFontFamilies, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                    field("Size", $draft.size, unit: "px")
                }
                HStack(spacing: 16) {
                    Toggle("Bold", isOn: $draft.bold)
                    Toggle("Italic", isOn: $draft.italic)
                    Spacer()
                    Text("⌘ Return to insert").font(.caption).foregroundColor(.secondary)
                }
            }
        }
    }

    private var previewFont: Font {
        let font = Font.custom(draft.family, size: CGFloat(min(36, max(10, Int(draft.size) ?? 18))))
        let weighted = draft.bold ? font.bold() : font
        return draft.italic ? weighted.italic() : weighted
    }

    private var canvasFields: some View {
        Group {
            Picker("Units", selection: Binding(get: { draft.unit }, set: { draft.changeUnit(to: $0) })) {
                ForEach(CanvasUnit.allCases, id: \.self) { unit in Text(unit.rawValue).tag(unit) }
            }
            .pickerStyle(SegmentedPickerStyle())
            .disabled(!input.canApply)
            HStack {
                field("Width", $draft.width, unit: draft.unit.symbol)
                Spacer()
                field("Height", $draft.height, unit: draft.unit.symbol)
            }
            if draft.unit != .pixels, case let .attributes(width, height) = input {
                Text("\(width) × \(height) px at 96 pixels per inch")
                    .foregroundColor(.secondary)
            }
            Text("Smaller dimensions crop the right or bottom edge. Extra space uses the background color.")
                .fixedSize(horizontal: false, vertical: true)
                .foregroundColor(.secondary)
            Toggle("Black and white", isOn: $draft.monochrome)
        }
    }

    private var transformFields: some View {
        Group {
            HStack {
                Text("Stretch").fontWeight(.medium)
                Spacer()
                Text(editor.selection == nil ? "Whole image" : "Selection")
                    .foregroundColor(.secondary)
            }
            HStack {
                field("Horizontal", $draft.horizontal, unit: "%")
                Spacer()
                field("Vertical", $draft.vertical, unit: "%")
            }
            Divider()
            HStack {
                Picker("Skew", selection: $draft.skewAcross) {
                    Text("Horizontal").tag(true)
                    Text("Vertical").tag(false)
                }
                .pickerStyle(SegmentedPickerStyle())
                field("Angle", $draft.degrees, unit: "°")
            }
            if case .transform(let plan) = input {
                Text("Result   \(plan.outputWidth) × \(plan.outputHeight) px")
                    .foregroundColor(.secondary)
            }
        }
    }

    private var colorFields: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 6).fill(draft.swatch).frame(width: 44, height: 44)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.35)))
            ColorPicker("Foreground", selection: $draft.swatch, supportsOpacity: false)
            Spacer()
            Text(String(format: "#%06X", UInt32(rgb: draft.swatch) & 0xFFFFFF))
                .font(.system(.body, design: .monospaced))
        }
    }

    private func field(_ label: String, _ value: Binding<String>, unit: String) -> some View {
        HStack(spacing: 5) {
            Text(label)
            TextField(label, text: value)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .frame(width: dialog == .attributes ? 76 : 60)
            Text(unit).foregroundColor(.secondary)
        }
    }
}

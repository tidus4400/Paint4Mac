import SwiftUI
import PaintCore

/// All fields are drafts. Only the confirmation button updates the drawing or palette.
struct EditorDialog: View {
    @ObservedObject var editor: Editor
    let dialog: Dialog

    @State private var text = ""
    @State private var family = "Helvetica"
    @State private var size = "18"
    @State private var bold = false
    @State private var italic = false
    @State private var width: String
    @State private var height: String
    @State private var monochrome = false
    @State private var horizontal = "100"
    @State private var vertical = "100"
    @State private var degrees = "0"
    @State private var skewAcross = true
    @State private var swatch: Color

    init(editor: Editor, dialog: Dialog) {
        self.editor = editor
        self.dialog = dialog
        _width = State(initialValue: String(editor.image.width))
        _height = State(initialValue: String(editor.image.height))
        let index = editor.colorIndex
        let color = editor.palette.indices.contains(index) ? editor.palette[index] : editor.foreground
        _swatch = State(initialValue: color.color)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(dialog.rawValue).font(.headline)
            switch dialog {
            case .text: textFields
            case .attributes: canvasFields
            case .transform: transformFields
            case .swatch: colorFields
            }
            if let problem {
                Text(problem).font(.callout).foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Divider()
            HStack {
                Spacer()
                Button("Cancel") { editor.dialog = nil }
                    .keyboardShortcut(.cancelAction)
                Button(confirmTitle, action: apply)
                    .keyboardShortcut(dialog == .text ? KeyboardShortcut(.return, modifiers: .command) : .defaultAction)
                    .disabled(problem != nil || (dialog == .text && text.isEmpty))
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
            TextEditor(text: $text)
                .font(previewFont)
                .frame(height: 124)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary.opacity(0.35)))
                .accessibilityLabel("Text to insert")
            HStack {
                Picker("Font", selection: $family) {
                    ForEach(NSFontManager.shared.availableFontFamilies, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }
                field("Size", $size, unit: "px")
            }
            HStack(spacing: 16) {
                Toggle("Bold", isOn: $bold)
                Toggle("Italic", isOn: $italic)
                Spacer()
                Text("⌘ Return to insert").font(.caption).foregroundColor(.secondary)
            }
        }
    }

    private var previewFont: Font {
        let font = Font.custom(family, size: CGFloat(min(36, max(10, Int(size) ?? 18))))
        let weighted = bold ? font.bold() : font
        return italic ? weighted.italic() : weighted
    }

    private var canvasFields: some View {
        Group {
            HStack {
                field("Width", $width, unit: "px")
                Spacer()
                field("Height", $height, unit: "px")
            }
            Text("Smaller dimensions crop the right or bottom edge. Extra space uses the background color.")
                .fixedSize(horizontal: false, vertical: true)
                .foregroundColor(.secondary)
            Toggle("Convert image to black and white", isOn: $monochrome)
        }
    }

    private var target: Bitmap { editor.selection?.content ?? editor.image }

    private var transformFields: some View {
        Group {
            HStack {
                Text("Stretch").fontWeight(.medium)
                Spacer()
                Text(editor.selection == nil ? "Whole image" : "Selection")
                    .foregroundColor(.secondary)
            }
            HStack {
                field("Horizontal", $horizontal, unit: "%")
                Spacer()
                field("Vertical", $vertical, unit: "%")
            }
            Divider()
            HStack {
                Picker("Skew", selection: $skewAcross) {
                    Text("Horizontal").tag(true)
                    Text("Vertical").tag(false)
                }
                .pickerStyle(SegmentedPickerStyle())
                field("Angle", $degrees, unit: "°")
            }
            if let plan, plan.valid {
                Text("Result   \(plan.outputWidth) × \(plan.outputHeight) px")
                    .foregroundColor(.secondary)
            }
        }
    }

    private var colorFields: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 6).fill(swatch).frame(width: 44, height: 44)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.secondary.opacity(0.35)))
            ColorPicker("Foreground", selection: $swatch, supportsOpacity: false)
            Spacer()
            Text(String(format: "#%06X", UInt32(rgb: NSColor(swatch)) & 0xFFFFFF))
                .font(.system(.body, design: .monospaced))
        }
    }

    private func field(_ label: String, _ value: Binding<String>, unit: String) -> some View {
        HStack(spacing: 5) {
            Text(label)
            TextField(label, text: value)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .frame(width: 60)
            Text(unit).foregroundColor(.secondary)
        }
    }

    private struct Transform {
        let width, height, dx, dy, outputWidth, outputHeight: Int
        var valid: Bool {
            Bitmap.isValidSize(width: width, height: height)
                && Bitmap.isValidSize(width: outputWidth, height: outputHeight)
        }
    }

    // Validate the intermediate stretch as well as the final size before allocating either.
    private var plan: Transform? {
        guard let x = Int(horizontal), (1...500).contains(x),
              let y = Int(vertical), (1...500).contains(y),
              let angle = Int(degrees), (0...89).contains(angle) else { return nil }
        let w = max(1, (target.width * x + 50) / 100)
        let h = max(1, (target.height * y + 50) / 100)
        let slope = tan(Double(angle) * .pi / 180)
        let extra = Int((Double(skewAcross ? h : w) * slope).rounded())
        return Transform(width: w, height: h, dx: skewAcross ? angle : 0, dy: skewAcross ? 0 : angle,
                         outputWidth: skewAcross ? w + extra : w, outputHeight: skewAcross ? h : h + extra)
    }

    private var problem: String? {
        let limit = "Use 1–32,768 pixels per side and at most 33,554,432 pixels in total."
        switch dialog {
        case .text:
            guard let size = Int(size), (1...512).contains(size) else { return "Use a font size from 1 to 512." }
            guard text.utf16.count <= 4096 else { return "Insert a shorter block of text." }
        case .attributes:
            guard let w = Int(width), let h = Int(height), Bitmap.isValidSize(width: w, height: h) else { return limit }
        case .transform:
            guard let plan else { return "Use whole numbers from 1 to 500% for stretch and 0 to 89° for skew." }
            guard plan.valid else { return limit }
        case .swatch:
            guard editor.palette.indices.contains(editor.colorIndex) else { return "Select a palette color first." }
        }
        return nil
    }

    private func apply() {
        guard problem == nil else { return }
        switch dialog {
        case .text:
            guard !text.isEmpty, let size = Int(size) else { return }
            let font = NSFontManager.shared.font(withFamily: family, traits: [], weight: 5, size: CGFloat(size))
            editor.addText(text, family: font?.fontName ?? family, size: size, bold: bold, italic: italic)
        case .attributes:
            guard let w = Int(width), let h = Int(height) else { return }
            if monochrome || w != editor.image.width || h != editor.image.height {
                editor.finish()
                editor.transform { source in
                    var result = source.resized(width: w, height: h, color: editor.background)
                    if monochrome {
                        for i in result.pixels.indices {
                            let rgb = result.pixels[i]
                            let r = Int(rgb >> 16 & 255), g = Int(rgb >> 8 & 255), b = Int(rgb & 255)
                            result.pixels[i] = 299 * r + 587 * g + 114 * b >= 128_000 ? 0xFFFFFFFF : 0xFF000000
                        }
                    }
                    return result
                }
            }
        case .transform:
            guard let plan else { return }
            let paper: UInt32 = editor.selection == nil ? editor.background : 0
            let scaled = target.width == plan.width && target.height == plan.height
                ? target : target.stretched(width: plan.width, height: plan.height)
            guard let result = scaled.skewed(horizontal: plan.dx, vertical: plan.dy, color: paper) else { return }
            editor.transform { _ in result }
        case .swatch:
            let rgb = UInt32(rgb: NSColor(swatch))
            editor.palette[editor.colorIndex] = rgb
            editor.foreground = rgb
        }
        editor.dialog = nil
    }
}

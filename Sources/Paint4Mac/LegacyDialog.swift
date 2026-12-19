import SwiftUI
import PaintCore

/// The host is still the editor's sheet, so close, quit and Finder requests
/// protect these drafts just as they do in the Mac interface.
private struct LegacyDialog<Content: View>: View {
    let title: String
    let width: CGFloat
    var help: String? = nil
    let close: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var showingHelp = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                Text(title).font(.custom("Arial-BoldMT", size: 12)).foregroundColor(.white)
                Spacer()
                if help != nil {
                    Button { showingHelp.toggle() } label: {
                        Text("?").bold().frame(width: 16, height: 14)
                    }.accessibilityLabel("Help")
                }
                Button(action: close) {
                    CaptionGlyph.close.frame(width: 16, height: 14)
                }.accessibilityLabel("Close")
            }
            .padding(.horizontal, 2).frame(height: 18).background(LegacyStyle.blue)
            VStack(alignment: .leading, spacing: 10) {
                content()
                if showingHelp, let help {
                    Text(help).fixedSize(horizontal: false, vertical: true)
                        .padding(5).frame(maxWidth: .infinity, alignment: .leading)
                        .background(UInt32(0xffffe1).color).border(Color.black)
                }
            }
            .padding(11)
        }
        .padding(3).frame(width: width)
        .font(LegacyStyle.font).foregroundColor(.black).buttonStyle(LegacyButtonStyle())
        .background(LegacyStyle.face).legacyBevel(.raised)
        .environment(\.colorScheme, .light)
    }
}

private func command(_ title: String, _ action: @escaping () -> Void) -> some View {
    Button(action: action) { Text(title).frame(width: 75, height: 23) }
}

private func radio(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
        HStack(spacing: 4) {
            ZStack {
                Circle().fill(Color.white).overlay(Circle().strokeBorder(LegacyStyle.shadow))
                if selected { Circle().fill(Color.black).padding(4) }
            }.frame(width: 13, height: 13)
            Text(label)
        }.contentShape(Rectangle())
    }
    .buttonStyle(PlainButtonStyle()).accessibility(addTraits: selected ? .isSelected : [])
}

struct LegacyChoiceDialog: View {
    let editor: Editor
    @State var draft: LegacyChoiceDraft

    var body: some View {
        LegacyDialog(title: draft.title, width: 260, close: { editor.sheet = nil }) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(draft.options, id: \.label) { option in
                        radio(option.label, selected: option == draft) { draft = option }
                    }
                }
                .padding(9).frame(maxWidth: .infinity, alignment: .leading).legacyBevel(.inset)
                VStack(spacing: 5) {
                    command("OK") { draft.apply(to: editor) }.keyboardShortcut(.defaultAction)
                    command("Cancel") { editor.sheet = nil }.keyboardShortcut(.cancelAction)
                }
            }
        }
    }
}

struct LegacyPasteDialog: View {
    let editor: Editor

    var body: some View {
        LegacyDialog(title: "Paint", width: 346, close: { editor.resolvePaste(.cancel) }) {
            Text("Enlarge the canvas to fit the image? Keeping the current size clips pixels outside the canvas.")
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                command("Enlarge") { editor.resolvePaste(.enlarge) }.keyboardShortcut(.defaultAction)
                command("Keep Size") { editor.resolvePaste(.keepSize) }
                command("Cancel") { editor.resolvePaste(.cancel) }.keyboardShortcut(.cancelAction)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

struct LegacyEditorDialog: View {
    @ObservedObject var editor: Editor
    @Binding var draft: DialogDraft
    let previewFont: Font

    private var width: CGFloat {
        switch draft.dialog {
        case .attributes: return 306
        case .transform: return 384
        case .text: return 460
        case .swatch: return 280
        }
    }

    private var help: String {
        switch draft.dialog {
        case .attributes: return "Smaller dimensions crop the right or bottom edge. Extra space uses the background color. Default restores 640 × 480 pixels."
        case .transform: return "Stretch each axis by a percentage of its current size. Choose one direction for skew and enter an angle in degrees."
        case .text: return "Choose a font and a pixel size. Press ⌘ Return to insert the text."
        case .swatch: return "Choose a basic color or open the color picker. OK changes this swatch and the foreground color."
        }
    }

    private func close() { editor.dialog = nil }

    var body: some View {
        let input = draft.validate(in: editor)
        LegacyDialog(title: draft.dialog.rawValue, width: width, help: help, close: close) {
            if draft.dialog == .swatch {
                colors
                HStack(spacing: 6) { actions(enabled: input.canApply) }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 12) {
                        switch draft.dialog {
                        case .attributes: attributes
                        case .transform: transform
                        case .text: text
                        case .swatch: EmptyView()
                        }
                    }
                    .frame(maxWidth: .infinity)
                    VStack(spacing: 5) { actions(enabled: input.canApply) }
                }
            }
            if let message = input.problem {
                Text(message).foregroundColor(UInt32(0x800000).color)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private func actions(enabled: Bool) -> some View {
        command(draft.dialog == .text ? "Insert" : "OK") { draft.apply(to: editor) }
            .keyboardShortcut(draft.dialog == .text ? KeyboardShortcut(.return, modifiers: .command) : .defaultAction)
            .disabled(!enabled)
        command("Cancel", close).keyboardShortcut(.cancelAction)
        if draft.dialog == .attributes {
            command("Default") { draft.restoreDefaultDimensions() }
        }
    }

    private func box<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 8).padding(.top, 13).padding(.bottom, 8)
            .frame(maxWidth: .infinity, minHeight: 41, alignment: .leading)
            .legacyBevel(.outset).padding(1).legacyBevel(.inset)
            .overlay(Text(title).padding(.horizontal, 3).background(LegacyStyle.face)
                .padding(.leading, 7).offset(y: -7), alignment: .topLeading)
    }

    private func field(_ label: String, _ value: Binding<String>, width: CGFloat) -> some View {
        TextField(label, text: value).textFieldStyle(PlainTextFieldStyle())
            .labelsHidden().padding(.horizontal, 5)
            .frame(width: width, height: 23).background(Color.white).legacyBevel(.sunken)
    }

    @ViewBuilder private var attributes: some View {
        HStack(spacing: 6) {
            Text("Width")
            field("Width", $draft.width, width: 45)
            Spacer(minLength: 0)
            Text("Height")
            field("Height", $draft.height, width: 45)
        }
        box("Units") {
            HStack(spacing: 8) {
                ForEach([CanvasUnit.inches, .centimeters, .pixels], id: \.self) { unit in
                    radio(unit == .centimeters ? "Cm" : unit.rawValue, selected: draft.unit == unit) {
                        draft.changeUnit(to: unit)
                    }
                }
            }
            .disabled(!draft.validate(in: editor).canApply)
        }
        box("Colors") {
            HStack(spacing: 8) {
                radio("Black and white", selected: draft.monochrome) { draft.monochrome = true }
                radio("Colors", selected: !draft.monochrome) { draft.monochrome = false }
            }
        }
        if draft.unit != .pixels, case let .attributes(width, height) = draft.validate(in: editor) {
            Text("\(width) × \(height) px at 96 pixels per inch")
        }
    }

    @ViewBuilder private var transform: some View {
        ForEach([false, true], id: \.self) { skew in
            box(skew ? "Skew" : "Stretch") {
                VStack(spacing: 4) {
                    transformRow(across: true, skew: skew)
                    transformRow(across: false, skew: skew)
                }
            }
        }
        if case .transform(let plan) = draft.validate(in: editor) {
            let target = editor.selection == nil ? "Image" : "Selection"
            Text("\(target)   \(plan.outputWidth) × \(plan.outputHeight) px")
        }
    }

    private func transformRow(across: Bool, skew: Bool) -> some View {
        let axis = across ? "Horizontal" : "Vertical"
        let active = !skew || draft.skewAcross == across
        let amount = skew ? $draft.degrees : (across ? $draft.horizontal : $draft.vertical)
        return HStack(spacing: 8) {
            (skew ? Self.skew : Self.stretch)
                .rotationEffect(.degrees(across ? 0 : 90)).scaleEffect(x: across ? 1 : -1)
            Group {
                if skew { radio(axis, selected: active) { draft.skewAcross = across } }
                else { Text(axis) }
            }
            .frame(width: 84, alignment: .leading)
            field(axis + (skew ? " skew" : " stretch"), active ? amount : .constant("0"), width: 66)
                .disabled(!active)
            Text(skew ? "Degrees" : "%")
        }
    }

    private static let stretch = example(skew: false)
    private static let skew = example(skew: true)

    private static func example(skew: Bool) -> LegacyPixelIcon {
        var image = Bitmap(width: 32, height: 32, color: 0)
        let ink: UInt32 = 0xff000080
        image.rectangle(.init(4, 9), .init(18, 24), color: 0xff808080, fill: .max)
        image.polygon([.init(skew ? 13 : 4, 9), .init(27, 9), .init(skew ? 18 : 27, 24), .init(4, 24)],
                      color: ink)
        image.line(.init(17, 4), .init(27, 4), color: ink)
        image.line(.init(24, 1), .init(27, 4), color: ink)
        image.line(.init(24, 7), .init(27, 4), color: ink)
        return LegacyPixelIcon(image)
    }

    @ViewBuilder private var text: some View {
        TextEditor(text: $draft.text)
            .font(previewFont).frame(height: 124).padding(2)
            .legacyBevel(.sunken).accessibilityLabel("Text to insert")
        HStack {
            Picker("Font", selection: $draft.family) {
                ForEach(NSFontManager.shared.availableFontFamilies, id: \.self) { Text($0).tag($0) }
            }
            Button { draft.bold.toggle() } label: { Text("B").bold().frame(width: 22, height: 22) }
                .buttonStyle(LegacyButtonStyle(selected: draft.bold)).accessibilityLabel("Bold")
            Button { draft.italic.toggle() } label: { Text("I").italic().frame(width: 22, height: 22) }
                .buttonStyle(LegacyButtonStyle(selected: draft.italic)).accessibilityLabel("Italic")
            field("Size", $draft.size, width: 45)
            Text("px")
        }
        Text("⌘ Return to insert")
    }

    // Six rows of original basic colors. The system picker handles custom shades.
    private static let basic: [UInt32] = [
        0xff8080, 0xffff80, 0x80ff80, 0x00ff80, 0x80ffff, 0x8080ff, 0xff80c0, 0xff80ff,
        0xff0000, 0xffff00, 0x80ff00, 0x00ff40, 0x00ffff, 0x0080ff, 0x8000ff, 0xff00ff,
        0xc00000, 0xff8000, 0x00ff00, 0x00c080, 0x0080c0, 0x0000ff, 0x8000c0, 0xff0080,
        0x800000, 0x804000, 0x008000, 0x008040, 0x008080, 0x000080, 0x400080, 0x800080,
        0x400000, 0x808000, 0x004000, 0x004040, 0x004080, 0x000040, 0x400040, 0x800040,
        0x000000, 0x404040, 0x606060, 0x808080, 0xa0a0a0, 0xc0c0c0, 0xe0e0e0, 0xffffff
    ]

    @ViewBuilder private var colors: some View {
        let current = UInt32(rgb: draft.swatch) & 0xffffff
        Text("Basic colors")
        VStack(spacing: 4) {
            ForEach(0..<6, id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(0..<8, id: \.self) { col in
                        let rgb = Self.basic[row * 8 + col]
                        Button { draft.swatch = rgb.color } label: {
                            rgb.color.frame(width: 24, height: 18).legacyBevel(.sunken)
                                .padding(2).border(current == rgb ? Color.black : Color.clear)
                        }
                        .buttonStyle(PlainButtonStyle())
                        .accessibility(label: Text(String(format: "#%06X", rgb)))
                        .accessibility(addTraits: current == rgb ? .isSelected : [])
                    }
                }
            }
        }
        HStack {
            ColorPicker("Custom color", selection: $draft.swatch, supportsOpacity: false)
            Spacer()
            Text(String(format: "#%06X", current))
        }
    }
}

import SwiftUI
import PaintCore

struct Workspace: View {
    @ObservedObject var editor: Editor

    static func minimumSize(legacy: Bool) -> NSSize {
        legacy ? NSSize(width: 520, height: 452) : NSSize(width: 790, height: 545)
    }

    var body: some View {
        let legacy = editor.legacyMode
        let minimum = Self.minimumSize(legacy: legacy)
        VStack(spacing: 0) {
            if legacy {
                LegacyTitleBar(editor: editor)
                LegacyMenuBar(editor: editor).frame(height: 20)
            } else {
                topBar
            }
            if !legacy, let draft = textBinding { textBar(draft) }
            if !legacy { Divider() }
            HStack(spacing: 0) {
                if editor.toolboxVisible {
                    if legacy {
                        LegacyToolbox(editor: editor)
                        LegacyStyle.light.frame(width: 1)
                    } else {
                        toolbox
                        Divider()
                    }
                }
                ZStack(alignment: .bottomTrailing) {
                    PixelCanvas(editor: editor)
                        .padding(legacy ? 2 : 0)
                        .overlay(Group {
                            if legacy { Color.clear.legacyBevel(.sunken).allowsHitTesting(false) }
                        })
                    if legacy {
                        if editor.thumbnailVisible && editor.zoom > 1 {
                            LegacyFloatingPanel(title: "Thumbnail", size: CGSize(width: 120, height: 120),
                                                close: { editor.thumbnailVisible = false }) {
                                Image(decorative: editor.image.cgImage, scale: 1).interpolation(.none)
                                    .fixedSize().frame(width: 108, height: 93, alignment: .topLeading)
                                    .clipped().background(LegacyStyle.shadow).padding(2).legacyBevel(.sunken)
                            }
                        }
                        if editor.textToolbarVisible, let draft = textBinding {
                            LegacyTextBar(editor: editor, draft: draft)
                        }
                    } else if editor.thumbnailVisible && editor.zoom > 1 {
                        Image(decorative: editor.image.cgImage, scale: 1)
                            .resizable().interpolation(.none).scaledToFit()
                            .frame(maxWidth: 180, maxHeight: 140)
                            .padding(6).background(Color(NSColor.windowBackgroundColor))
                            .cornerRadius(6).shadow(radius: 4).padding(18)
                            .allowsHitTesting(false)
                    }
                }
            }
            if editor.colorsVisible {
                if legacy { LegacyPalette(editor: editor) }
                else {
                    Divider()
                    Palette(editor: editor)
                }
            }
            if editor.statusVisible {
                if legacy { LegacyStatus(editor: editor) }
                else {
                    Divider()
                    status
                }
            }
        }
        .padding(legacy ? 4 : 0)
        .background(legacy ? LegacyStyle.face : Color(NSColor.windowBackgroundColor))
        .overlay(Group {
            if legacy { Color.clear.legacyBevel(.raised).allowsHitTesting(false) }
        })
        .frame(minWidth: minimum.width, idealWidth: 920, minHeight: minimum.height, idealHeight: 655)
        .overlay(Group {
            if editor.bitmapVisible {
                Button {
                    editor.bitmapVisible = false
                    editor.requestFocus?()
                } label: {
                    ZStack {
                        Color.black
                        Image(decorative: editor.image.cgImage, scale: 1)
                            .resizable().interpolation(.none).scaledToFit()
                    }.contentShape(Rectangle())
                }
                .buttonStyle(PlainButtonStyle())
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel("Return to editor")
                .help("Click or press Escape to return to the editor")
            }
        })
        .navigationTitle(editor.title)
        .modifier(FilePanels(editor: editor))
        .sheet(item: $editor.sheet) { sheet in
            switch sheet {
            case .help: LegacyHelp(editor: editor)
            case .choice(let draft): LegacyChoiceDialog(editor: editor, draft: draft)
            case .edit(let dialog): EditorDialog(editor: editor, dialog: dialog)
            case .paste: PasteSizeDialog(editor: editor)
            }
        }
        .alert(item: $editor.warning) { warning in
            Alert(title: Text(warning.message), dismissButton: .default(Text("OK")))
        }
    }

    private var toolbox: some View {
        VStack(spacing: 6) {
            ForEach(0..<8, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(0..<2, id: \.self) { col in
                        let tool = Tool.allCases[row * 2 + col]
                        Button { editor.choose(tool) } label: {
                            ToolIcon(tool: tool)
                                .frame(width: 36, height: 36)
                                .foregroundColor(editor.tool == tool ? .white : .primary)
                                .background(RoundedRectangle(cornerRadius: 7)
                                    .fill(editor.tool == tool ? Color.blue : Color.primary.opacity(0.055)))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(PlainButtonStyle())
                        .help(tool.rawValue)
                        .accessibility(addTraits: editor.tool == tool ? .isSelected : [])
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
    }

    private func action(_ symbol: String, _ name: String, _ perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Image(systemName: symbol).font(.system(size: 15, weight: .medium))
                .frame(width: 26, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle()).help(name).accessibility(label: Text(name))
    }

    private var topBar: some View {
        HStack(spacing: 9) {
            Group {
                action("doc.badge.plus", "New") { editor.newImage() }
                action("folder", "Open") { editor.requestImport(.open) }
                action("square.and.arrow.down", "Save") { editor.save() }
            }.disabled(!editor.canPresent)
            Divider().frame(height: 20)
            action("arrow.uturn.backward", "Undo") { editor.undo() }.disabled(!editor.canUndo)
            action("arrow.uturn.forward", "Redo") { editor.redo() }.disabled(!editor.canRedo)
            Divider().frame(height: 20)
            Text(editor.tool.rawValue).font(.headline).padding(.horizontal, 4)
            options
            Spacer(minLength: 0)
            action("minus.magnifyingglass", "Zoom out") { editor.changeZoom(-1) }.disabled(editor.zoom == 1)
            Picker("Zoom", selection: $editor.zoom) {
                ForEach(Editor.scales, id: \.self) { z in Text("\(z * 100)%").tag(z) }
            }.labelsHidden().frame(width: 78)
            action("plus.magnifyingglass", "Zoom in") { editor.changeZoom(1) }.disabled(editor.zoom == 8)
        }
        .padding(.horizontal, 14).frame(height: 47)
    }

    // Big Sur can read the previous toolbar during its removal.
    // Keep that read valid without reviving an accepted draft.
    private var textBinding: Binding<DialogDraft>? {
        guard let draft = editor.textDraft else { return nil }
        return Binding(get: { editor.textDraft ?? draft }, set: {
            if editor.textDraft != nil { editor.textDraft = $0 }
        })
    }

    private func textBar(_ draft: Binding<DialogDraft>) -> some View {
        let input = draft.wrappedValue.validate(in: editor)
        return HStack {
            if editor.textToolbarVisible {
                Picker("Font", selection: draft.family) {
                    ForEach(NSFontManager.shared.availableFontFamilies, id: \.self) { name in
                        Text(name).tag(name)
                    }
                }.frame(width: 190)
                Picker("Size", selection: draft.size) {
                    ForEach([8, 9, 10, 11, 12, 14, 16, 18, 20, 22, 24, 26, 28, 36, 48, 72], id: \.self) { pt in
                        Text("\(pt) pt").tag(String((pt * 96 + 36) / 72))
                    }
                }.frame(width: 110)
                Toggle("Bold", isOn: draft.bold)
                Toggle("Italic", isOn: draft.italic)
            }
            Spacer()
            if let problem = input.problem { Text(problem).font(.caption).foregroundColor(.red) }
            Button("Cancel") { editor.cancel() }.keyboardShortcut(.cancelAction)
            Button("Insert") { editor.commitText() }
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!input.canApply)
        }
        .padding(.horizontal, 14).padding(.bottom, 8)
    }

    @ViewBuilder private var options: some View {
        if editor.tool.hasWidth {
            Picker("Size", selection: $editor.activeSize) {
                ForEach([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 16, 24, 32], id: \.self) { n in Text("\(n) px").tag(n) }
            }
            .frame(width: 110)
        }
        if editor.tool.isShape {
            Picker("Fill", selection: $editor.fill) {
                ForEach(FillMode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.labelsHidden().frame(width: 135)
        } else if editor.tool == .brush {
            Picker("Tip", selection: $editor.brushTip) {
                Text("Round").tag(BrushTip.round)
                Text("Square").tag(BrushTip.square)
                Text("Slash").tag(BrushTip.slash)
                Text("Backslash").tag(BrushTip.backslash)
            }.labelsHidden().frame(width: 110)
        } else if editor.tool.isSelection || editor.tool == .text {
            Toggle("Draw opaque", isOn: $editor.opaque)
        } else if editor.tool == .sample, let color = editor.samplePreview {
            RoundedRectangle(cornerRadius: 3)
                .fill(color.color)
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.secondary))
                .frame(width: 32, height: 20)
                .accessibilityLabel("Sampled color")
        } else if editor.tool == .zoom {
            HStack(spacing: 3) {
                ForEach([1, 2, 6, 8], id: \.self) { scale in
                    Button("\(scale)×") { editor.useMagnifier(scale) }
                        .foregroundColor(editor.zoom == scale ? .accentColor : .primary)
                        .accessibility(addTraits: editor.zoom == scale ? .isSelected : [])
                }
            }
            Toggle("Show grid", isOn: $editor.grid).disabled(editor.zoom < 4)
        }
    }

    private var status: some View {
        HStack(spacing: 14) {
            Text(editor.toolTip).lineLimit(1)
            Spacer()
            if let p = editor.cursor {
                Text("\(p.x), \(p.y)").font(.system(size: 12, design: .monospaced))
            }
            if let r = editor.marquee ?? editor.textBox ?? editor.selection?.bounds {
                Text("\(editor.tool == .text ? "Text" : "Selection") \(Int(r.width)) × \(Int(r.height))")
            }
            Divider().frame(height: 14)
            Button { editor.dialog = .attributes } label: {
                Text("\(editor.image.width) × \(editor.image.height) px")
            }.buttonStyle(PlainButtonStyle()).help("Image attributes").disabled(!editor.canPresent)
        }
        .font(.system(size: 12)).foregroundColor(.secondary)
        .padding(.horizontal, 14).frame(height: 28)
    }
}

private struct Palette: View {
    @ObservedObject var editor: Editor

    private func chip(_ value: UInt32) -> some View {
        RoundedRectangle(cornerRadius: 5)
            .fill(value.color)
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.primary.opacity(0.2)))
    }

    private func picker(_ label: String, color: Binding<UInt32>) -> some View {
        ColorPicker(label, selection: Binding(
            get: { color.wrappedValue.color },
            set: { color.wrappedValue = UInt32(rgb: $0) }
        ), supportsOpacity: false)
        .labelsHidden().help(label)
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(spacing: 3) {
                HStack(spacing: 6) {
                    picker("Foreground", color: $editor.foreground)
                    Button {
                        let old = editor.foreground
                        editor.foreground = editor.background
                        editor.background = old
                    } label: { Image(systemName: "arrow.left.arrow.right") }
                    .buttonStyle(PlainButtonStyle()).help("Swap colors")
                    picker("Background", color: $editor.background)
                }
                Text("Ink   /   Paper").font(.caption).foregroundColor(.secondary)
            }
            .frame(width: 105)
            Divider().frame(height: 45)
            VStack(spacing: 4) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: 4) {
                        ForEach(0..<14, id: \.self) { col in
                            let i = row * 14 + col
                            chip(editor.swatches[i])
                                .frame(minWidth: 18, maxWidth: 34, minHeight: 22, maxHeight: 22)
                                .overlay(SwatchInput(editor: editor, index: i))
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            Button {
                editor.colorIndex = editor.palette.firstIndex(of: editor.foreground) ?? 0
                editor.dialog = .swatch
            } label: { Label("Edit Colors", systemImage: "paintpalette") }
            .disabled(editor.monochrome || !editor.canPresent)
        }
        .padding(.horizontal, 14).frame(height: 68)
    }
}

/// SwiftUI on Big Sur does not distinguish the right mouse button in a tap gesture.
struct SwatchInput: NSViewRepresentable {
    let editor: Editor
    let index: Int

    func pick(right: Bool, count: Int) {
        if right { editor.background = editor.swatches[index] }
        else if count == 2 && !editor.monochrome && editor.canPresent {
            editor.colorIndex = index
            editor.dialog = .swatch
        }
        else { editor.foreground = editor.swatches[index] }
    }

    final class HitView: NSView {
        var pick: ((Bool, Int) -> Void)?
        override func mouseDown(with event: NSEvent) { pick?(event.modifierFlags.contains(.control), event.clickCount) }
        override func rightMouseDown(with event: NSEvent) { pick?(true, event.clickCount) }
    }
    func makeNSView(context: Context) -> HitView {
        let view = HitView()
        view.toolTip = "Click for foreground, right-click for background, double-click to edit"
        return view
    }
    func updateNSView(_ view: HitView, context: Context) { view.pick = pick }
}

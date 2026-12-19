import SwiftUI
import PaintCore

struct LegacyTitleBar: View {
    @ObservedObject var editor: Editor
    @Environment(\.controlActiveState) private var activity
    @State private var maximized = false

    var body: some View {
        HStack(spacing: 0) {
            LegacyToolIcon.palette
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { NSApp.mainWindow?.performClose(nil) }
            Text((editor.url?.lastPathComponent ?? "untitled") + " - Paint")
                .font(.custom("Arial-BoldMT", size: 12))
                .foregroundColor(.white).lineLimit(1).truncationMode(.middle)
                .padding(.leading, 3)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .overlay(TitleDrag())
            control("Minimize", glyph: .minimize) { NSApp.mainWindow?.performMiniaturize(nil) }
            control(maximized ? "Restore" : "Maximize", glyph: maximized ? .restore : .maximize) {
                NSApp.mainWindow?.performZoom(nil)
            }
            control("Close", glyph: .close) { NSApp.mainWindow?.performClose(nil) }.padding(.leading, 2)
        }
        .padding(.horizontal, 2).frame(height: 18)
        .background(activity == .inactive ? LegacyStyle.shadow : LegacyStyle.blue)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResizeNotification)) { event in
            if let window = event.object as? PaintWindow { maximized = window.isZoomed }
        }
    }

    private func control(_ name: String, glyph: CaptionGlyph, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            glyph.frame(width: 16, height: 14)
        }
        .buttonStyle(LegacyButtonStyle()).accessibility(label: Text(name)).help(name)
    }
}

private struct TitleDrag: NSViewRepresentable {
    final class Handle: NSView {
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 { window?.performZoom(nil) }
            else { window?.performDrag(with: event) }
        }
    }

    func makeNSView(context: Context) -> Handle { Handle() }
    func updateNSView(_ view: Handle, context: Context) {}
}

enum CaptionGlyph: Shape {
    case minimize, maximize, restore, close

    func path(in rect: CGRect) -> Path {
        var path = Path()
        func block(_ x: Int, _ y: Int, _ w: Int, _ h: Int) {
            path.addRect(CGRect(x: x, y: y, width: w, height: h))
        }
        switch self {
        case .minimize: block(4, 9, 6, 2)
        case .maximize:
            block(3, 3, 9, 2)
            block(3, 5, 1, 5)
            block(11, 5, 1, 5)
            block(3, 10, 9, 1)
        case .restore:
            block(6, 2, 7, 2)
            block(6, 4, 1, 1)
            block(12, 4, 1, 4)
            block(10, 7, 2, 1)
            block(3, 5, 7, 2)
            block(3, 7, 1, 4)
            block(9, 7, 1, 4)
            block(3, 10, 7, 1)
        case .close:
            for i in 0..<7 {
                block(4 + i, 3 + i, 2, 1)
                block(10 - i, 3 + i, 2, 1)
            }
        }
        return path
    }
}

struct LegacyPalette: View {
    @ObservedObject var editor: Editor

    private func chip(_ value: UInt32) -> some View {
        value.color.frame(width: 14, height: 14).legacyBevel(.raised)
    }

    var body: some View {
        HStack(spacing: 0) {
            Button {
                let old = editor.foreground
                editor.foreground = editor.background
                editor.background = old
            } label: {
                ZStack(alignment: .topLeading) {
                    LegacyStyle.dither
                    chip(editor.background).offset(x: 12, y: 13)
                    chip(editor.foreground).offset(x: 5, y: 6)
                }
                .frame(width: 31, height: 32).legacyBevel(.inset)
            }
            .buttonStyle(PlainButtonStyle()).help("Swap colors").accessibilityLabel("Swap colors")
            VStack(spacing: 0) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<14, id: \.self) { column in
                            let i = row * 14 + column
                            editor.swatches[i].color.frame(width: 16, height: 16)
                                .legacyBevel(.sunken).overlay(SwatchInput(editor: editor, index: i))
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 7).frame(height: 49, alignment: .top)
        .overlay(LegacyRule(), alignment: .top)
    }
}

struct LegacyRule: View {
    var body: some View {
        VStack(spacing: 0) {
            LegacyStyle.shadow.frame(height: 1)
            LegacyStyle.light.frame(height: 1)
        }
    }
}

struct LegacyStatus: View {
    @ObservedObject var editor: Editor
    @State private var toolChosen = false

    // Keep instructions readable in the first pane even at the compact window size.
    private var hint: String {
        if let message = editor.textDraft?.validate(in: editor).problem { return message }
        if !toolChosen && editor.tool == .pencil && editor.cursor == nil {
            return "For Help, click Help Topics on the Help Menu."
        }
        switch editor.tool {
        case .lasso: return "Trace a shape. Release to close it."
        case .select: return "Drag to select. Option-drag to copy."
        case .eraser: return "Right-drag to replace the foreground color."
        case .bucket: return "Click a region to fill it."
        case .sample: return "Drag to preview a color. Release to pick it."
        case .zoom: return "Click to switch between zoom and actual size."
        case .pencil: return "Draw freehand. Hold Shift to lock direction."
        case .text: return editor.textDraft == nil ? "Click or drag a text box." : editor.toolTip
        case .polygon: return "Drag the first edge. Double-click to finish."
        case .curve where editor.toolTip == Tool.curve.tip: return "Draw a line, then bend it twice."
        default: return editor.toolTip
        }
    }

    var body: some View {
        let size = editor.canvasPreviewSize ?? (editor.marquee ?? editor.textBox ?? editor.selection?.bounds)?.size
        HStack(spacing: 2) {
            field(hint)
            field(editor.cursor.map { "\($0.x),\($0.y)" } ?? "", icon: Self.pointer).frame(width: 115)
            field(size.map { "\(Int($0.width)) × \(Int($0.height))" } ?? "", icon: Self.dimension).frame(width: 115)
        }
        .font(LegacyStyle.font).foregroundColor(.black)
        .padding(.leading, 4).padding(.top, 2)
        .frame(height: 23)
        .overlay(LegacyRule(), alignment: .top)
        .onChange(of: editor.tool) { _ in toolChosen = true }
    }

    private func field(_ text: String, icon: LegacyPixelIcon? = nil) -> some View {
        HStack(spacing: 4) {
            icon
            Text(text).lineLimit(1)
        }
        .padding(.horizontal, 3)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .legacyBevel(.inset)
    }

    private static let pointer: LegacyPixelIcon = {
        var bitmap = Bitmap(width: 12, height: 12, color: 0)
        bitmap.line(.init(0, 5), .init(10, 5), color: 0xff000000)
        bitmap.line(.init(5, 0), .init(5, 10), color: 0xff000000)
        bitmap.rectangle(.init(3, 3), .init(8, 8), color: 0xff000000, fill: 0xffffffff)
        bitmap[5, 5] = 0xff000000
        return LegacyPixelIcon(bitmap)
    }()

    private static let dimension: LegacyPixelIcon = {
        var bitmap = Bitmap(width: 12, height: 12, color: 0)
        bitmap.rectangle(.init(0, 2), .init(11, 10), color: 0xff000000)
        bitmap.line(.init(2, 4), .init(9, 4), color: 0xffffffff)
        bitmap.line(.init(2, 4), .init(2, 7), color: 0xffffffff)
        return LegacyPixelIcon(bitmap)
    }()
}

struct LegacyFloatingPanel<Content: View>: View {
    let title: String
    let size: CGSize
    var trailing = false
    let close: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var origin: CGPoint?
    @GestureState private var translation = CGSize.zero

    var body: some View {
        GeometryReader { area in
            let start = origin ?? CGPoint(x: trailing ? area.size.width - size.width - 22 : 14, y: 14)
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Text(title).padding(.leading, 3).foregroundColor(.white)
                        .font(.custom("Arial-BoldMT", size: 11))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                            .updating($translation) { value, state, _ in state = value.translation }
                            .onEnded { origin = position(start, $0.translation, in: area.size) })
                    Button(action: close) { CaptionGlyph.close.frame(width: 16, height: 14) }
                        .buttonStyle(LegacyButtonStyle()).accessibility(label: Text("Close " + title))
                }
                .frame(height: 15).background(LegacyStyle.shadow)
                content().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(4).frame(width: size.width, height: size.height)
            .background(LegacyStyle.face).legacyBevel(.raised)
            .offset(x: position(start, translation, in: area.size).x,
                    y: position(start, translation, in: area.size).y)
        }
    }

    private func position(_ start: CGPoint, _ distance: CGSize, in area: CGSize) -> CGPoint {
        CGPoint(x: max(2, min(area.width - size.width - 2, start.x + distance.width)),
                y: max(2, min(area.height - size.height - 2, start.y + distance.height)))
    }
}

struct LegacyTextBar: View {
    let editor: Editor
    @Binding var draft: DialogDraft
    private static let sizes = [8, 9, 10, 11, 12, 14, 16, 18, 20, 22, 24, 26, 28, 36, 48, 72]

    var body: some View {
        LegacyFloatingPanel(title: "Fonts", size: CGSize(width: 343, height: 50), trailing: true,
                            close: { editor.textToolbarVisible = false }) {
            HStack(spacing: 7) {
                picker("Font", draft.family, NSFontManager.shared.availableFontFamilies) { draft.family = $0 }
                    .frame(width: 164)
                let size = Self.sizes.first { String(($0 * 96 + 36) / 72) == draft.size }
                picker("Size", String(size ?? 8), Self.sizes.map(String.init)) { value in
                    if let points = Int(value) { draft.size = String((points * 96 + 36) / 72) }
                }.frame(width: 72)
                HStack(spacing: 0) {
                    style("Bold", Text("B").bold(), $draft.bold)
                    style("Italic", Text("I").italic(), $draft.italic)
                    style("Underline", Text("U").underline(), $draft.underline)
                }
            }
        }
        .font(LegacyStyle.font).foregroundColor(.black)
    }

    private func style(_ label: String, _ symbol: Text, _ flag: Binding<Bool>) -> some View {
        Button { flag.wrappedValue.toggle() } label: { symbol.frame(width: 23, height: 22) }
            .buttonStyle(LegacyButtonStyle(selected: flag.wrappedValue))
            .accessibility(label: Text(label)).help(label)
    }

    private func picker(_ label: String, _ selection: String, _ choices: [String],
                        _ change: @escaping (String) -> Void) -> some View {
        HStack(spacing: 0) {
            Text(selection).lineLimit(1).padding(.leading, 4)
            Spacer(minLength: 0)
            Text("▼").font(.system(size: 9)).frame(width: 16, height: 17)
                .background(LegacyStyle.face).legacyBevel(.raised)
        }
        .padding(2).frame(height: 21).background(Color.white).legacyBevel(.sunken)
        .overlay(LegacyList(label: label, choices: choices, selection: selection, change: change))
    }
}

/// Keep native font-list scrolling, keyboard search and accessibility behind the compact field.
private struct LegacyList: NSViewRepresentable {
    let label: String
    let choices: [String]
    let selection: String
    let change: (String) -> Void

    final class ListButton: NSPopUpButton {
        var changed: ((String) -> Void)?
        @objc func selectValue() {
            if let value = titleOfSelectedItem { changed?(value) }
        }
    }

    func makeNSView(context: Context) -> ListButton {
        let button = ListButton(frame: .zero, pullsDown: false)
        button.addItems(withTitles: choices)
        button.setAccessibilityLabel(label)
        button.isTransparent = true
        button.target = button
        button.action = #selector(ListButton.selectValue)
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return button
    }

    func updateNSView(_ button: ListButton, context: Context) {
        button.selectItem(withTitle: selection)
        button.changed = change
    }
}

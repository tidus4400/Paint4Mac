import SwiftUI
import PaintCore

/// A tool change preserves any Mac-only size until a preset is chosen.
enum LegacyToolOption: Hashable {
    case opaque(Bool), eraser(Int), scale(Int), brush(BrushTip, Int), spray(Int), stroke(Int), fill(FillMode)

    static func choices(for tool: Tool) -> [[Self]] {
        switch tool {
        case .lasso, .select, .text: return [[.opaque(true)], [.opaque(false)]]
        case .eraser: return [4, 6, 8, 10].map { [.eraser($0)] }
        case .zoom: return [1, 2, 6, 8].map { [.scale($0)] }
        case .brush:
            return BrushTip.allCases.map { tip in
                (tip == .round ? [7, 4, 1] : [8, 5, 2]).map { .brush(tip, $0) }
            }
        case .spray: return [[.spray(4), .spray(8)], [.spray(12)]]
        case .line, .curve: return (1...5).map { [.stroke($0)] }
        case .rectangle, .polygon, .ellipse, .rounded: return FillMode.allCases.map { [.fill($0)] }
        case .pencil, .bucket, .sample: return []
        }
    }

    func apply(to editor: Editor) {
        switch self {
        case .opaque(let value): editor.opaque = value
        case .eraser(let size): editor.eraser = size
        case .scale(let zoom): editor.useMagnifier(zoom)
        case .brush(let tip, let size):
            editor.brushTip = tip
            editor.brush = size
        case .spray(let radius): editor.radius = radius
        case .stroke(let width): editor.stroke = width
        case .fill(let mode): editor.fill = mode
        }
    }

    func isSelected(in editor: Editor) -> Bool {
        switch self {
        case .opaque(let value): return editor.opaque == value
        case .eraser(let size): return editor.eraser == size
        case .scale(let zoom): return editor.zoom == zoom
        case .brush(let tip, let size): return editor.brushTip == tip && editor.brush == size
        case .spray(let radius): return editor.radius == radius
        case .stroke(let width): return editor.stroke == width
        case .fill(let mode): return editor.fill == mode
        }
    }

    var label: String {
        switch self {
        case .opaque(let value): return value ? "Draw opaque" : "Draw transparent"
        case .eraser(let size): return "Eraser, \(size) px"
        case .scale(let zoom): return "Zoom to \(zoom * 100)%"
        case .brush(let tip, let size): return "\(String(describing: tip).capitalized) brush, \(size) px"
        case .spray(let radius): return "Airbrush radius, \(radius) px"
        case .stroke(let width): return "Line width, \(width) px"
        case .fill(let mode): return mode.rawValue
        }
    }
}

struct LegacyToolbox: View {
    @ObservedObject var editor: Editor

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<8, id: \.self) { row in
                HStack(spacing: 0) {
                    toolButton(Tool.allCases[row * 2])
                    toolButton(Tool.allCases[row * 2 + 1])
                }.padding(.leading, 4)
            }
            options.padding(.top, 3).padding(.leading, 8)
            Spacer(minLength: 0)
        }
        .frame(width: 56, alignment: .leading)
        .background(LegacyStyle.face)
        .overlay(LegacyRule().allowsHitTesting(false), alignment: .top)
    }

    private func toolButton(_ tool: Tool) -> some View {
        let selected = editor.tool == tool
        return Button { editor.choose(tool) } label: {
            LegacyToolIcon(tool: tool)
        }
        .buttonStyle(ToolButtonStyle(selected: selected))
        .help(tool.rawValue)
        .accessibility(label: Text(tool.rawValue))
        .accessibility(addTraits: selected ? .isSelected : [])
    }

    private var options: some View {
        VStack(spacing: 0) {
            if let color = editor.samplePreview {
                color.color.accessibility(label: Text("Sampled color"))
            } else {
                ForEach(LegacyToolOption.choices(for: editor.tool), id: \.self) { row in
                    HStack(spacing: 0) {
                        ForEach(row, id: \.self) { option in
                            optionButton(option)
                        }
                    }
                }
            }
        }
        .frame(width: 39, height: editor.tool.isShape || editor.tool == .line || editor.tool == .curve ? 60 : 64)
        .frame(width: 41, height: 66).legacyBevel(.inset)
    }

    private func optionButton(_ option: LegacyToolOption) -> some View {
        let selected = option.isSelected(in: editor)
        return Button { option.apply(to: editor) } label: {
            option.preview.frame(width: option.highlight.width, height: option.highlight.height)
        }
        .buttonStyle(OptionStyle(selected: selected))
        .help(option.label)
        .accessibility(label: Text(option.label))
        .accessibility(addTraits: selected ? .isSelected : [])
    }
}

private struct ToolButtonStyle: ButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        // Explicit insets keep the even-sized icon on whole points inside the odd-sized button.
        let inset: CGFloat = configuration.isPressed ? 6 : (selected ? 5 : 4)
        return configuration.label
            .offset(x: inset, y: inset)
            .frame(width: 25, height: 25, alignment: .topLeading)
            .background(configuration.isPressed ? Self.held : (selected ? Self.checked : Self.raised))
            .contentShape(Rectangle())
    }

    private static let raised = face(sunken: false)
    private static let held = face(sunken: true)
    private static let checked = face(sunken: true, checked: true)

    private static func face(sunken: Bool, checked: Bool = false) -> LegacyPixelIcon {
        let silver = LegacyStyle.faceRGB, shadow = LegacyStyle.shadowRGB
        let black: UInt32 = 0xff000000, white: UInt32 = 0xffffffff
        var image = Bitmap(width: 25, height: 25, color: silver)
        // The bottom and right edges own both corners where the colors meet.
        func rim(_ inset: Int, _ light: UInt32, _ dark: UInt32) {
            let last = 24 - inset
            for i in inset..<last {
                image[i, inset] = light
                image[inset, i] = light
                image[i, last] = dark
                image[last, i] = dark
            }
            image[last, last] = dark
        }
        rim(0, sunken ? black : white, sunken ? white : black)
        rim(1, sunken ? shadow : silver, sunken ? silver : shadow)
        if checked {
            for y in 2...22 {
                for x in 2...22 where (x + y).isMultiple(of: 2) { image[x, y] = white }
            }
        }
        return LegacyPixelIcon(image)
    }
}

private struct OptionStyle: ButtonStyle {
    let selected: Bool

    func makeBody(configuration: Configuration) -> some View {
        let active = selected || configuration.isPressed
        return configuration.label
            .foregroundColor(active ? LegacyStyle.light : LegacyStyle.dark)
            .background(active ? LegacyStyle.blue : LegacyStyle.face)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
    }
}

private extension LegacyToolOption {
    // The full cell is clickable, even where the highlight leaves a gap.
    var highlight: CGSize {
        switch self {
        case .opaque: return CGSize(width: 39, height: 29)
        case .eraser: return CGSize(width: 14, height: 14)
        case .scale: return CGSize(width: 39, height: 13)
        case .brush: return CGSize(width: 11, height: 12)
        case .spray(let radius): return CGSize(width: radius == 12 ? 35 : 17, height: radius == 12 ? 28 : 24)
        case .stroke: return CGSize(width: 35, height: 10)
        case .fill: return CGSize(width: 35, height: 18)
        }
    }

    @ViewBuilder var preview: some View {
        switch self {
        case .opaque(let value):
            value ? Self.opaqueImage : Self.transparentImage
        case .eraser(let side):
            Rectangle().frame(width: CGFloat(side), height: CGFloat(side))
        case .scale(let zoom):
            HStack(spacing: 4) {
                Text("\(zoom)x").font(LegacyStyle.font).lineLimit(1)
                if zoom > 1 {
                    Rectangle().frame(width: CGFloat(zoom), height: CGFloat(zoom))
                }
            }
        case .brush, .spray:
            Self.samples[self]!
        case .stroke(let width):
            Rectangle().frame(width: 27, height: CGFloat(width))
        case .fill(let mode):
            ZStack {
                if mode != .outline { LegacyStyle.shadow }
                if mode != .solid { Rectangle().strokeBorder(lineWidth: 2) }
            }
            .frame(width: 27, height: 10)
        }
    }

    private static let opaqueImage = selection(opaque: true)
    private static let transparentImage = selection(opaque: false)

    /// Show the same floating blue shape with and without its paper.
    private static func selection(opaque: Bool) -> LegacyPixelIcon {
        var image = Bitmap(width: 31, height: 24)
        image.rectangle(.init(2, 2), .init(22, 16), color: 0xff008000, fill: 0xff00ff00)
        if opaque { image.rectangle(.init(9, 6), .init(28, 21), color: .max, fill: .max) }
        image.ellipse(.init(11, 8), .init(26, 19), color: 0xff000080, fill: 0xff0000ff)
        return LegacyPixelIcon(image)
    }

    /// Cache these masks because cursor movements also refresh the toolbox.
    private static let samples: [Self: LegacyPixelIcon] = {
        var result: [Self: LegacyPixelIcon] = [:]
        for option in (choices(for: .brush) + choices(for: .spray)).joined() {
            switch option {
            case .brush(let tip, let size):
                var stamp = Bitmap(width: size, height: size, color: 0)
                let center = PixelPoint(size / 2, size / 2)
                stamp.line(center, center, color: .max, size: size, tip: tip)
                result[option] = LegacyPixelIcon(stamp, template: true)
            case .spray(let radius):
                let side = radius * 2 + 1
                var dots = Bitmap(width: side, height: side, color: 0)
                for y in -radius...radius {
                    for x in -radius...radius where x * x + y * y <= radius * radius {
                        if (x + y).isMultiple(of: 2) { dots[x + radius, y + radius] = .max }
                    }
                }
                result[option] = LegacyPixelIcon(dots, template: true)
            default: break
            }
        }
        return result
    }()
}

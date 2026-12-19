import SwiftUI
import PaintCore

/// One logical point per original screen pixel, including on Retina displays.
enum LegacyStyle {
    static let faceRGB: UInt32 = 0xffc0c0c0
    static let shadowRGB: UInt32 = 0xff808080
    static let face = faceRGB.color
    static let light = Color.white
    static let shadow = shadowRGB.color
    static let dark = Color.black
    static let blue = UInt32(0x000080).color
    static let font = Font.custom("Arial", size: 12)

    static let tile: CGImage = {
        var bitmap = Bitmap(width: 2, height: 2)
        bitmap[0, 0] = faceRGB
        bitmap[1, 1] = faceRGB
        return bitmap.cgImage
    }()

    static var dither: some View {
        Checker().fill(light, style: FillStyle(antialiased: false)).background(face)
    }

    private struct Checker: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            for y in 0..<Int(rect.height) {
                for x in stride(from: (y + 1) % 2, to: Int(rect.width), by: 2) {
                    path.addRect(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
            return path
        }
    }
}

/// SwiftUI can smooth a bitmap as the display scale changes, even with image
/// interpolation disabled. Cache one path per color on the original pixel grid.
struct LegacyPixelIcon: View {
    private let layers: [(ink: UInt32, path: Path)]
    private let size: CGSize
    private let template: Bool

    init(_ bitmap: Bitmap, template: Bool = false) {
        self.template = template
        size = CGSize(width: bitmap.width, height: bitmap.height)
        var paths: [UInt32: Path] = [:]
        for y in 0..<bitmap.height {
            var x = 0
            while x < bitmap.width {
                let start = x, ink = bitmap[x, y]
                repeat { x += 1 } while x < bitmap.width && bitmap[x, y] == ink
                if ink != 0 {
                    paths[ink, default: Path()].addRect(CGRect(x: start, y: y, width: x - start, height: 1))
                }
            }
        }
        layers = paths.map { ($0.key, $0.value) }
    }

    var body: some View {
        ZStack {
            ForEach(layers, id: \.ink) { layer in
                if template {
                    layer.path.fill(style: FillStyle(antialiased: false))
                } else {
                    layer.path.fill(layer.ink.color, style: FillStyle(antialiased: false))
                }
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

enum LegacyBevel {
    case raised, sunken, inset, outset
}

extension View {
    func legacyBevel(_ edge: LegacyBevel) -> some View {
        overlay(LegacyBorder(edge: edge).allowsHitTesting(false))
    }
}

private struct LegacyBorder: View {
    let edge: LegacyBevel

    var body: some View {
        ZStack {
            switch edge {
            case .raised:
                rim(LegacyStyle.light, LegacyStyle.dark)
                rim(LegacyStyle.face, LegacyStyle.shadow).padding(1)
            case .sunken:
                rim(LegacyStyle.shadow, LegacyStyle.light)
                rim(LegacyStyle.dark, LegacyStyle.face).padding(1)
            case .inset: rim(LegacyStyle.shadow, LegacyStyle.light)
            case .outset: rim(LegacyStyle.light, LegacyStyle.shadow)
            }
        }
    }

    private func rim(_ top: Color, _ bottom: Color) -> some View {
        ZStack {
            Corner().fill(top)
            Corner().fill(bottom).rotationEffect(.degrees(180))
        }
    }

    private struct Corner: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.addRect(CGRect(x: 0, y: 0, width: rect.width - 1, height: 1))
            path.addRect(CGRect(x: 0, y: 1, width: 1, height: rect.height - 1))
            return path
        }
    }
}

struct LegacyButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var selected = false

    func makeBody(configuration: Configuration) -> some View {
        let pressed = selected || configuration.isPressed
        return configuration.label
            .foregroundColor(enabled ? LegacyStyle.dark : LegacyStyle.shadow)
            .offset(x: pressed ? 1 : 0, y: pressed ? 1 : 0)
            .background(LegacyStyle.face)
            .legacyBevel(pressed ? .sunken : .raised)
            .contentShape(Rectangle())
    }
}

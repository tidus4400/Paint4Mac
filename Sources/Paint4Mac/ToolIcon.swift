import SwiftUI

/// Original glyphs on a 22-point grid. Both layers inherit the button's tint.
struct ToolIcon: View {
    let tool: Tool

    var body: some View {
        let paths = glyph
        let weight: CGFloat = [.text, .line, .curve].contains(tool) ? 2 : 1.6
        ZStack {
            paths.outline.stroke(style: StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round))
            paths.solid.fill()
        }
        .frame(width: 22, height: 22)
        .accessibility(label: Text(tool.rawValue))
    }

    private var glyph: (outline: Path, solid: Path) {
        var ink = Path()
        var solid = Path()
        let box = CGRect(x: 2.5, y: 4.5, width: 17, height: 13)

        switch tool {
        case .lasso:
            ink.move(to: point(5, 13))
            ink.addCurve(to: point(5, 6), control1: point(1.5, 11), control2: point(2.5, 8))
            ink.addCurve(to: point(18, 5), control1: point(8, 3), control2: point(15, 2))
            ink.addCurve(to: point(8, 15), control1: point(23, 11), control2: point(14, 16))
            ink.addEllipse(in: CGRect(x: 4.5, y: 12.5, width: 3.5, height: 3.5))
            ink.move(to: point(7, 16))
            ink.addCurve(to: point(15, 17), control1: point(9, 20.5), control2: point(13, 20))

        case .select:
            // Keep each corner intact so the marquee reads clearly at 1x.
            ink.trace((5, 4), (2.5, 4), (2.5, 6.5))
            ink.trace((17, 4), (19.5, 4), (19.5, 6.5))
            ink.trace((5, 18), (2.5, 18), (2.5, 15.5))
            ink.trace((17, 18), (19.5, 18), (19.5, 15.5))
            ink.trace((9, 4), (13, 4))
            ink.trace((9, 18), (13, 18))
            ink.trace((2.5, 10), (2.5, 12))
            ink.trace((19.5, 10), (19.5, 12))

        case .eraser:
            ink.trace((2, 13), (12.5, 2.5), (19.5, 9.5), (10, 19), (8, 19))
            ink.closeSubpath()
            ink.trace((6.5, 8.5), (13.5, 15.5))
            ink.trace((10, 19), (20, 19))

        case .bucket:
            ink.trace((2, 10.5), (9, 3.5), (17.5, 12), (10.5, 19))
            ink.closeSubpath()
            ink.trace((9, 2), (9, 9))
            solid.dot(9, 9, radius: 1.4)
            solid.trace((3.5, 12), (17.5, 12), (10.5, 19))
            solid.move(to: point(18.5, 13.5))
            solid.addCurve(to: point(18.5, 19.5), control1: point(17, 16), control2: point(15, 19.5))
            solid.addCurve(to: point(18.5, 13.5), control1: point(22, 19.5), control2: point(20, 16))

        case .sample:
            ink.trace((11.5, 6.5), (4.5, 13.5), (3, 19), (8.5, 17.5), (15.5, 10.5))
            ink.trace((10, 5), (17, 12))
            solid.trace((11, 6.5), (14.5, 3))
            solid.addCurve(to: point(19, 7.5), control1: point(17.5, 0), control2: point(22, 4.5))
            solid.addLine(to: point(15.5, 11))
            solid.trace((3, 19), (8.5, 17.5), (11, 15), (4, 15))

        case .zoom:
            ink.addEllipse(in: CGRect(x: 2.5, y: 2.5, width: 13, height: 13))
            ink.trace((6, 9), (12, 9))
            ink.trace((9, 6), (9, 12))
            ink.trace((14, 14), (19, 19))
            solid.trace((13, 15), (15, 13), (20, 18), (18, 20))

        case .pencil:
            ink.trace((2.5, 19.5), (4, 13.5), (15, 2.5), (19.5, 7), (8.5, 18))
            ink.closeSubpath()
            ink.trace((12.5, 5), (17, 9.5))
            ink.trace((4, 13.5), (8.5, 18))
            solid.trace((2.5, 19.5), (3.3, 16.3), (5.7, 18.7))

        case .brush:
            ink.move(to: point(7.5, 11.5))
            ink.addQuadCurve(to: point(17, 3), control: point(12, 6))
            ink.addCurve(to: point(19, 5), control1: point(19, 1.5), control2: point(20.5, 3))
            ink.addQuadCurve(to: point(10.5, 14.5), control: point(16, 10))
            ink.trace((10, 9), (13, 12))
            solid.move(to: point(7.5, 11))
            solid.addCurve(to: point(2, 19), control1: point(2, 12), control2: point(6, 17))
            solid.addCurve(to: point(11, 14.5), control1: point(6, 20), control2: point(11, 19))

        case .spray:
            ink.addRoundedRect(in: CGRect(x: 10, y: 9, width: 9, height: 10),
                               cornerSize: CGSize(width: 1.5, height: 1.5))
            ink.trace((10.5, 9.5), (12.5, 6.5), (16.5, 6.5), (18.5, 9.5))
            solid.addRect(CGRect(x: 12.5, y: 3, width: 4, height: 3.5))
            solid.dot(9, 5)
            solid.dot(6, 3.5)
            solid.dot(6, 6.5)
            solid.dot(3, 2)
            solid.dot(3, 5)
            solid.dot(3, 8)

        case .text:
            ink.trace((4.5, 18.5), (10.5, 3.5), (11.5, 3.5), (17.5, 18.5))
            ink.trace((7, 13), (15, 13))
            ink.trace((2.5, 18.5), (6.5, 18.5))
            ink.trace((15.5, 18.5), (19.5, 18.5))

        case .line:
            ink.trace((3, 19), (19, 3))

        case .curve:
            ink.move(to: point(3, 18))
            ink.addCurve(to: point(11, 11), control1: point(1.5, 9), control2: point(7, 6))
            ink.addCurve(to: point(19, 4), control1: point(15, 16), control2: point(20.5, 13))

        case .rectangle:
            ink.addRect(box)
        case .polygon:
            ink.trace((2.5, 9), (10, 2.5), (19.5, 7), (15, 12), (18, 19), (5, 17))
            ink.closeSubpath()
        case .ellipse:
            ink.addEllipse(in: box)
        case .rounded:
            ink.addRoundedRect(in: box, cornerSize: CGSize(width: 4.5, height: 4.5), style: .circular)
        }
        return (ink, solid)
    }
}

private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
    CGPoint(x: x, y: y)
}

private extension Path {
    mutating func trace(_ start: (CGFloat, CGFloat), _ rest: (CGFloat, CGFloat)...) {
        move(to: point(start.0, start.1))
        for (x, y) in rest { addLine(to: point(x, y)) }
    }

    mutating func dot(_ x: CGFloat, _ y: CGFloat, radius: CGFloat = 1) {
        addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }
}

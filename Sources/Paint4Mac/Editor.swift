import SwiftUI
import PaintCore

enum Dialog: String, Identifiable {
    case attributes = "Attributes", transform = "Stretch and Skew", text = "Insert Text", swatch = "Edit Color"
    var id: String { rawValue }
}

struct Selection {
    var content: Bitmap
    var origin: PixelPoint
    var underlay: Bitmap
    var bounds: CGRect {
        CGRect(x: origin.x, y: origin.y, width: content.width, height: content.height)
    }
}

/// One document. A drag and all its intermediate previews count as one undo step.
final class Editor: ObservableObject {
    private(set) var revision: UInt64 = 0
    var image = Bitmap(width: 640, height: 480) {
        didSet {
            revision &+= 1
            objectWillChange.send()
        }
    }
    lazy var saved = image
    @Published var url: URL?
    @Published var depth: BMPDepth = .trueColor
    @Published var tool: Tool = .pencil
    @Published var foreground: UInt32 = 0xff000000
    @Published var background: UInt32 = 0xffffffff
    @Published var palette: [UInt32] = [
        0xff000000, 0xff737373, 0xff821314, 0xff827a14, 0xff127235, 0xff007e82, 0xff192979,
        0xff76247b, 0xff904d23, 0xffc76723, 0xff5d643a, 0xff405777, 0xff564476, 0xffa5335e,
        0xffffffff, 0xffcacaca, 0xffff2424, 0xffffdf00, 0xff24e24e, 0xff00e0e0, 0xff255dff,
        0xffe435db, 0xffedb18d, 0xffff9733, 0xffb9ec66, 0xff75bfff, 0xffb49aff, 0xffff98bf
    ]
    @Published var opaque = false
    @Published var fill: FillMode = .outline
    @Published var brushTip: BrushTip = .round
    @Published var stroke = 1
    @Published var brush = 5
    @Published var eraser = 8
    @Published var radius = 9
    @Published var zoom = 1
    @Published var grid = false
    @Published var toolboxVisible = true
    @Published var colorsVisible = true
    @Published var statusVisible = true
    @Published var thumbnailVisible = false
    @Published var dialog: Dialog?
    @Published var cursor: PixelPoint?
    @Published var selection: Selection?
    @Published var marquee: CGRect?
    @Published var past: [Bitmap] = []
    @Published var future: [Bitmap] = []
    var colorIndex = 0
    var textOrigin = PixelPoint(0, 0)
    var textInk: UInt32 = 0
    var textPaper: UInt32 = 0
    var requestFocus: (() -> Void)?
    var zoomAnchor: PixelPoint?
    static let scales = [1, 2, 4, 6, 8]

    private var before: Bitmap?
    private var start = PixelPoint(0, 0)
    private var last = PixelPoint(0, 0)
    private var ink: UInt32 = 0
    private var paper: UInt32 = 0
    private var secondary = false
    private var points: [PixelPoint] = []
    private var movingFrom: PixelPoint?
    private var timer: Timer?
    private var previousTool: Tool = .pencil

    init() { saved = image }

    var dirty: Bool { image != saved }
    var title: String { (url?.lastPathComponent ?? "Untitled") + (dirty ? " — Edited" : "") }
    var activeSize: Int {
        get {
            switch tool {
            case .brush: return brush
            case .eraser: return eraser
            case .spray: return radius
            default: return stroke
            }
        }
        set {
            switch tool {
            case .brush: brush = newValue
            case .eraser: eraser = newValue
            case .spray: radius = newValue
            default: stroke = newValue
            }
        }
    }

    func choose(_ next: Tool) {
        finish()
        if tool != .sample { previousTool = tool }
        tool = next
        requestFocus?()
    }

    func reset(_ bitmap: Bitmap, url: URL? = nil, depth: BMPDepth = .trueColor) {
        finish()
        image = bitmap
        saved = bitmap
        self.url = url
        self.depth = depth
        past = []
        future = []
        zoom = 1
        grid = false
    }

    func record(_ original: Bitmap) {
        guard image != original else { return }
        past = Array((past + [original]).suffix(3))
        future = []
    }

    private func completeGesture() {
        timer?.invalidate()
        timer = nil
        if let before { record(before) }
        before = nil
        points = []
        marquee = nil
        movingFrom = nil
    }

    func finish() {
        completeGesture()
        selection = nil
    }

    func cancel() {
        if let before { image = before }
        self.before = nil
        finish()
    }

    func undo() {
        if before != nil { cancel(); return }
        finish()
        guard let old = past.popLast() else { return }
        future.append(image)
        image = old
    }

    func redo() {
        finish()
        guard let next = future.popLast() else { return }
        past.append(image)
        image = next
    }

    func transform(_ operation: (Bitmap) -> Bitmap) {
        completeGesture()
        let old = image
        if var selected = selection {
            selected.content = operation(selected.content)
            selection = selected
            renderSelection()
        } else {
            image = operation(image)
        }
        record(old)
    }

    func selectAll() {
        choose(.select)
        selection = Selection(content: image, origin: PixelPoint(0, 0),
                              underlay: Bitmap(width: image.width, height: image.height, color: background))
    }

    func clear() {
        completeGesture()
        let old = image
        image = selection?.underlay ?? Bitmap(width: image.width, height: image.height, color: background)
        selection = nil
        record(old)
    }

    func renderSelection() {
        guard let selected = selection else { return }
        var result = selected.underlay
        result.paste(selected.content, at: selected.origin, transparent: opaque ? nil : background)
        image = result
    }

    func insert(_ bitmap: Bitmap) {
        choose(.select)
        let old = image
        if bitmap.width > image.width || bitmap.height > image.height {
            let alert = NSAlert()
            alert.messageText = "Enlarge the canvas to fit the image?"
            alert.informativeText = "Keeping the current size clips pixels outside the canvas."
            alert.addButton(withTitle: "Enlarge")
            alert.addButton(withTitle: "Keep Size")
            alert.addButton(withTitle: "Cancel")
            switch alert.runModal() {
            case .alertFirstButtonReturn:
                let w = max(bitmap.width, image.width), h = max(bitmap.height, image.height)
                guard Bitmap.isValidSize(width: w, height: h) else { warn("The combined image is too large."); return }
                image = image.resized(width: w, height: h, color: background)
            case .alertSecondButtonReturn: break
            default: return
            }
        }
        selection = Selection(content: bitmap, origin: PixelPoint(0, 0), underlay: image)
        renderSelection()
        record(old)
    }

    func changeZoom(_ delta: Int, anchor: PixelPoint? = nil) {
        let i = (Self.scales.firstIndex(of: zoom) ?? 0) + delta
        guard Self.scales.indices.contains(i) else { return }
        zoomAnchor = anchor
        zoom = Self.scales[i]
    }

    private func clipped(_ p: PixelPoint) -> PixelPoint {
        PixelPoint(max(0, min(p.x, image.width - 1)), max(0, min(p.y, image.height - 1)))
    }

    func down(_ p: PixelPoint, right: Bool, option: Bool, clicks: Int) {
        guard p == clipped(p) else { return }
        start = p
        last = p
        if before == nil {
            ink = right ? background : foreground
            paper = right ? foreground : background
            secondary = right
        }
        if var sel = selection, sel.bounds.contains(CGPoint(x: p.x, y: p.y)) {
            before = image
            movingFrom = sel.origin
            if option {
                sel.underlay = image
                selection = sel
            }
            return
        }
        selection = nil
        switch tool {
        case .zoom: changeZoom(right ? -1 : 1, anchor: p)
        case .sample:
            if right { background = image[p.x, p.y] } else { foreground = image[p.x, p.y] }
            tool = previousTool
        case .text:
            textOrigin = p
            textInk = ink
            textPaper = paper
            dialog = .text
        case .polygon:
            if before == nil { before = image }
            if clicks >= 2 && points.count >= 3 {
                previewPolygon(points)
                completeGesture()
            } else {
                if points.last != p { points.append(p) }
                previewPolygon(points)
            }
        default:
            if before == nil { before = image }
            if tool == .lasso { points = [p] }
            if tool == .bucket { image.floodFill(at: p, color: ink) }
            if tool == .spray {
                timer = Timer.scheduledTimer(withTimeInterval: 0.045, repeats: true) { [weak self] _ in
                    guard let self, self.before != nil else { return }
                    self.image.spray(at: self.last, color: self.ink, radius: self.radius)
                }
            }
            drag(p, shift: false)
        }
    }

    private var interior: UInt32? {
        switch fill {
        case .outline: return nil
        case .both: return paper
        case .solid: return ink
        }
    }
    private func previewPolygon(_ vertices: [PixelPoint]) {
        guard var preview = before else { return }
        if vertices.count == 2 { preview.line(vertices[0], vertices[1], color: ink, size: stroke) }
        if vertices.count >= 3 { preview.polygon(vertices, color: ink, size: stroke, fill: interior) }
        image = preview
    }
    func hover(_ p: PixelPoint) {
        cursor = p
        if tool == .polygon && before != nil { previewPolygon(points + [p]) }
    }

    func drag(_ position: PixelPoint, shift: Bool) {
        guard let base = before else { return }
        var p = clipped(position)
        if let origin = movingFrom {
            selection?.origin = origin.offset(p.x - start.x, p.y - start.y)
            renderSelection()
            return
        }
        if shift && (tool == .line || tool.isShape) { p = p.constrained(from: start, line: tool == .line) }
        switch tool {
        case .select, .lasso:
            if tool == .lasso && p != points.last { points.append(p) }
            marquee = bounds(of: tool == .lasso ? points : [start, p])
        case .pencil, .brush:
            image.line(last, p, color: ink, size: tool == .pencil ? 1 : brush, tip: tool == .pencil ? .round : brushTip)
        case .eraser:
            image.line(last, p, color: background, size: eraser, tip: .square, replacing: secondary ? foreground : nil)
        case .spray:
            image.spray(at: p, color: ink, radius: radius)
        case .line, .curve, .rectangle, .rounded, .ellipse:
            var result = base
            switch tool {
            case .rectangle, .rounded:
                result.rectangle(start, p, color: ink, size: stroke, fill: interior, radius: tool == .rounded ? 12 : 0)
            case .ellipse: result.ellipse(start, p, color: ink, size: stroke, fill: interior)
            case .curve where points.count >= 2:
                result.curve(points[0], points[1], control: points.count == 2 ? p : points[2],
                             control2: points.count == 2 ? nil : p, color: ink, size: stroke)
            default: result.line(start, p, color: ink, size: stroke)
            }
            image = result
        default: break
        }
        last = p
    }

    private func bounds(of vertices: [PixelPoint]) -> CGRect {
        let xs = vertices.map(\.x), ys = vertices.map(\.y)
        let x = xs.min() ?? 0, y = ys.min() ?? 0
        return CGRect(x: x, y: y, width: (xs.max() ?? 0) - x + 1, height: (ys.max() ?? 0) - y + 1)
    }

    func up(_ p: PixelPoint, shift: Bool) {
        guard before != nil, tool != .polygon else { return }
        if last != p || movingFrom != nil { drag(p, shift: shift) }
        if tool == .curve {
            if points.isEmpty { points = [start, last]; return }
            if points.count == 2 { points.append(last); return }
        }
        if tool.isSelection && movingFrom == nil, let rect = marquee,
           (rect.width > 1 || rect.height > 1), tool == .select || points.count >= 3 {
            let a = PixelPoint(Int(rect.minX), Int(rect.minY))
            let b = PixelPoint(Int(rect.maxX) - 1, Int(rect.maxY) - 1)
            let mask = tool == .lasso ? points : nil
            var underlay = image
            underlay.clear(a, b, color: background, mask: mask)
            selection = Selection(content: image.cropped(a, b, mask: mask), origin: a, underlay: underlay)
        }
        completeGesture()
    }
}

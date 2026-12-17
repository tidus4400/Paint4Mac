import SwiftUI
import PaintCore

enum Dialog: String, Identifiable {
    case attributes = "Attributes", transform = "Stretch and Skew", text = "Insert Text", swatch = "Edit Color"
    var id: String { rawValue }
}

enum EditorSheet: Identifiable {
    case edit(Dialog)
    case paste(Bitmap)

    var id: String {
        switch self {
        case .edit(let dialog): return dialog.id
        case .paste: return "Paste Size"
        }
    }
}

struct Selection {
    let content: Bitmap
    let hasMask: Bool
    var origin: PixelPoint
    var underlay: Bitmap

    init(content: Bitmap, origin: PixelPoint, underlay: Bitmap) {
        self.content = content
        self.origin = origin
        self.underlay = underlay
        hasMask = content.pixels.contains(0)
    }

    func contains(_ point: PixelPoint) -> Bool {
        // Out-of-bounds and masked pixels both read as zero. Paper is still selectable.
        content[point.x - origin.x, point.y - origin.y] != 0
    }

    var bounds: CGRect {
        CGRect(x: origin.x, y: origin.y, width: content.width, height: content.height)
    }
}

/// One document. A drag and all its intermediate previews count as one undo step.
final class Editor: ObservableObject {
    private(set) var revision: UInt64 = 0
    var image = Bitmap(width: 640, height: 480) {
        didSet {
            if monochrome { image.makeMonochrome(patterned: true) }
            revision &+= 1
            objectWillChange.send()
        }
    }
    lazy var saved = image { didSet { savedMode = monochrome } }
    private var savedMode = false
    @Published private(set) var monochrome = false
    var swatches: [UInt32] {
        monochrome ? Self.grays : palette
    }
    private static let grays = (0..<28).map { i -> UInt32 in
        let level = i < 14 ? i : 41 - i
        return 0xff000000 | UInt32(level * 255 / 27) * 0x010101
    }
    @Published var url: URL?
    @Published var depth: BMPDepth = .trueColor
    private var colorDepth: BMPDepth = .trueColor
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
    @Published var bitmapVisible = false
    @Published var textToolbarVisible = true
    @Published var sheet: EditorSheet?
    var dialog: Dialog? {
        get { if case .edit(let dialog) = sheet { return dialog }; return nil }
        set { sheet = newValue.map(EditorSheet.edit) }
    }
    @Published var warning: EditorWarning?
    @Published var isImporting = false
    @Published var isExportingPalette = false
    var importKind: ImportKind = .open
    var canPresent: Bool {
        sheet == nil && warning == nil && !isImporting && !isExportingPalette
    }
    @Published var cursor: PixelPoint?
    // A trace can change shape while its bounding rectangle stays the same.
    @Published var selection: Selection? { didSet { revision &+= 1 } }
    @Published var marquee: CGRect? { didSet { revision &+= 1 } }
    var lassoTrace: [PixelPoint] { tool == .lasso && marquee != nil ? points : [] }
    private struct Snapshot {
        let bitmap: Bitmap
        let monochrome: Bool
    }
    @Published private var history: [Snapshot] = []
    @Published private var redoStack: [Snapshot] = []
    var past: [Bitmap] { history.map(\.bitmap) }
    var future: [Bitmap] { redoStack.map(\.bitmap) }
    var colorIndex = 0
    var textOrigin = PixelPoint(0, 0)
    var textInk: UInt32 = 0
    var textPaper: UInt32 = 0
    var files = FileActions()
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

    var canUndo: Bool { before != nil || !history.isEmpty }
    var canRedo: Bool { before == nil && !redoStack.isEmpty }
    var dirty: Bool { savedMode != monochrome || image != saved }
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
        monochrome = depth == .monochrome
        image = bitmap
        saved = image
        self.url = url
        self.depth = depth
        colorDepth = depth == .monochrome ? .trueColor : depth
        history = []
        redoStack = []
        zoomAnchor = nil
        bitmapVisible = false
        cursor = nil
        zoom = 1
        grid = false
    }

    func setAttributes(width: Int, height: Int, monochrome newMode: Bool) {
        guard Bitmap.isValidSize(width: width, height: height),
              width != image.width || height != image.height || monochrome != newMode else { return }
        finish()
        let old = image, oldMode = monochrome
        var result = image.resized(width: width, height: height, color: background)
        if newMode && !oldMode { result.makeMonochrome(patterned: false) }
        setMode(newMode)
        image = result
        record(old, previousMode: oldMode)
    }

    private func setMode(_ enabled: Bool) {
        guard monochrome != enabled else { return }
        if enabled { colorDepth = depth == .monochrome ? .trueColor : depth }
        monochrome = enabled
        depth = enabled ? .monochrome : colorDepth
    }

    func record(_ original: Bitmap, previousMode: Bool? = nil) {
        let mode = previousMode ?? monochrome
        guard image != original || mode != monochrome else { return }
        history.append(Snapshot(bitmap: original, monochrome: mode))
        if history.count > 3 { history.removeFirst() }
        redoStack.removeAll()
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
        guard let old = history.popLast() else { return }
        redoStack.append(Snapshot(bitmap: image, monochrome: monochrome))
        setMode(old.monochrome)
        image = old.bitmap
    }

    func redo() {
        finish()
        guard let next = redoStack.popLast() else { return }
        history.append(Snapshot(bitmap: image, monochrome: monochrome))
        setMode(next.monochrome)
        image = next.bitmap
    }

    func transform(_ operation: (Bitmap) -> Bitmap) {
        completeGesture()
        let old = image
        if let selected = selection {
            selection = Selection(content: operation(selected.content), origin: selected.origin,
                                  underlay: selected.underlay)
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
        guard canPresent else { return }
        if bitmap.width > image.width || bitmap.height > image.height {
            sheet = .paste(bitmap)
        } else {
            paste(bitmap, enlarge: false)
        }
    }

    enum PasteSize { case enlarge, keepSize, cancel }

    func resolvePaste(_ size: PasteSize) {
        guard case .paste(let bitmap) = sheet else { return }
        sheet = nil
        if size != .cancel { paste(bitmap, enlarge: size == .enlarge) }
    }

    private func paste(_ bitmap: Bitmap, enlarge: Bool) {
        let old = image
        var underlay = old
        if enlarge {
            let w = max(bitmap.width, old.width), h = max(bitmap.height, old.height)
            guard Bitmap.isValidSize(width: w, height: h) else { warn("The combined image is too large."); return }
            underlay = old.resized(width: w, height: h, color: background)
        }
        // Switching tools commits any current selection. Wait until paste is accepted.
        choose(.select)
        var inserted = bitmap
        if monochrome { inserted.makeMonochrome(patterned: true) }
        selection = Selection(content: inserted, origin: PixelPoint(0, 0), underlay: underlay)
        renderSelection()
        record(old)
    }

    func changeZoom(_ delta: Int, anchor: PixelPoint? = nil) {
        let current = Self.scales.firstIndex(of: zoom) ?? 0
        let next = min(Self.scales.count - 1, max(0, current + delta))
        guard next != current else { return }
        zoomAnchor = anchor
        zoom = Self.scales[next]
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
        if var sel = selection, sel.contains(p) {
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
            // Only the freehand trace retains earlier extrema as the pointer returns.
            let initial = CGRect(x: start.x, y: start.y, width: 1, height: 1)
            let area = tool == .lasso ? (marquee ?? initial) : initial
            marquee = area.union(CGRect(x: p.x, y: p.y, width: 1, height: 1))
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

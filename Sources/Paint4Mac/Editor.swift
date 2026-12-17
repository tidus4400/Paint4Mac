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
        0xff000000, 0xff808080, 0xff800000, 0xff808000, 0xff008000, 0xff008080, 0xff000080,
        0xff800080, 0xff808040, 0xff004040, 0xff0080ff, 0xff004080, 0xff4000ff, 0xff804000,
        0xffffffff, 0xffc0c0c0, 0xffff0000, 0xffffff00, 0xff00ff00, 0xff00ffff, 0xff0000ff,
        0xffff00ff, 0xffffff80, 0xff00ff80, 0xff80ffff, 0xff8080ff, 0xffff0080, 0xffff8040
    ]
    @Published var opaque = false
    @Published var fill: FillMode = .outline
    @Published var brushTip: BrushTip = .round
    @Published var stroke = 1
    @Published var clickCurveEndpoints = true
    @Published var brush = 4
    @Published var eraser = 8
    @Published var radius = 4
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
        sheet == nil && textDraft == nil && warning == nil && !isImporting && !isExportingPalette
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
    private(set) var textBox: CGRect?
    @Published var textDraft: DialogDraft? {
        didSet {
            if textDraft == nil { textBox = nil }
            else { growTextBox() }
        }
    }
    var textInterior: CGRect? {
        guard let box = textBox else { return nil }
        return CGRect(x: box.minX, y: box.minY, width: box.width - 1, height: box.height - 1)
    }
    var textInset: CGFloat { min(2, floor(((textInterior?.width ?? 1) - 1) / 2)) }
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
    private struct CurveDraft {
        enum Input { case pressed, dragged, clicked }
        let start: PixelPoint
        var input: Input = .pressed
        var end: PixelPoint?
        var firstBend: PixelPoint?
    }
    @Published private var curve: CurveDraft?
    var drawingCurve: Bool { curve != nil }
    var toolTip: String {
        guard tool == .curve else { return tool.tip }
        guard let curve else {
            return clickCurveEndpoints ? "Click both endpoints or drag a line, then bend it twice." : tool.tip
        }
        if curve.end == nil && curve.input == .clicked { return "Click the other endpoint. Esc cancels." }
        if curve.end != nil {
            return curve.firstBend == nil ? "Click or drag the first bend. Esc cancels."
                                          : "Click or drag the second bend to finish. Esc cancels."
        }
        return "Release at the other endpoint. Esc cancels."
    }
    private var movingFrom: PixelPoint?
    private var timer: Timer?
    private var previousTool: Tool = .pencil
    private var magnification = 4

    init() { saved = image }

    var canUndo: Bool { textDraft == nil && (before != nil || !history.isEmpty) }
    var canRedo: Bool { textDraft == nil && before == nil && !redoStack.isEmpty }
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
        guard commitText() else { return }
        if tool == .curve && before != nil {
            cancel()
        } else {
            if tool == .polygon && points.count >= 3 { previewPolygon(points, closed: true) }
            finish()
        }
        if tool != .sample && tool != .zoom { previousTool = tool }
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
        if curve != nil { curve = nil }
        marquee = nil
        movingFrom = nil
    }

    func finish() {
        completeGesture()
        selection = nil
    }

    func cancel() {
        if textDraft != nil { textDraft = nil }
        if let before { image = before }
        self.before = nil
        finish()
    }

    func undo() {
        guard textDraft == nil else { return }
        if before != nil { cancel(); return }
        finish()
        guard let old = history.popLast() else { return }
        redoStack.append(Snapshot(bitmap: image, monochrome: monochrome))
        setMode(old.monochrome)
        image = old.bitmap
    }

    func redo() {
        guard textDraft == nil else { return }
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
        guard textDraft == nil else { return }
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
        let w = max(bitmap.width, image.width), h = max(bitmap.height, image.height)
        guard !enlarge || Bitmap.isValidSize(width: w, height: h) else {
            warn("The combined image is too large.")
            return
        }
        // Resolve unfinished tools only after accepting the paste. Snapshot
        // the resulting drawing so undo cannot restore a discarded preview.
        choose(.select)
        let old = image
        let underlay = enlarge ? old.resized(width: w, height: h, color: background) : old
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

    func useMagnifier(_ scale: Int, anchor: PixelPoint? = nil) {
        guard tool == .zoom, Self.scales.contains(scale) else { return }
        if scale > 1 { magnification = scale }
        zoomAnchor = anchor
        zoom = scale
        tool = previousTool
    }

    private func clipped(_ p: PixelPoint) -> PixelPoint {
        PixelPoint(max(0, min(p.x, image.width - 1)), max(0, min(p.y, image.height - 1)))
    }

    func down(_ p: PixelPoint, right: Bool, option: Bool, clicks: Int) {
        guard p == clipped(p) else { return }
        if textDraft != nil {
            commitText()
            return
        }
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
        case .zoom:
            useMagnifier(zoom == 1 ? magnification : 1, anchor: p)
        case .sample:
            if right { background = image[p.x, p.y] } else { foreground = image[p.x, p.y] }
            tool = previousTool
        case .text:
            textBox = nil
            // Option-click keeps the Mac sheet available for pixel-size input.
            if option {
                textOrigin = p
                dialog = .text
                return
            }
            before = image
            drag(p, shift: false)
        case .curve:
            if curve == nil {
                before = image
                curve = CurveDraft(start: p)
            }
            drag(p, shift: false)
        case .polygon:
            if before == nil {
                before = image
                points = [p]
            } else if clicks >= 2 && points.count >= 3 {
                previewPolygon(points, closed: true)
                completeGesture()
            } else {
                previewPolygon(points + [p])
            }
        default:
            if before == nil { before = image }
            if tool == .lasso { points = [p] }
            if tool == .bucket { image.floodFill(at: p, color: ink) }
            if tool == .spray {
                // About 18 bursts per second on a stationary reference hold.
                timer = Timer.scheduledTimer(withTimeInterval: 0.055, repeats: true) { [weak self] _ in
                    guard let self, self.before != nil else { return }
                    self.image.spray(at: self.last, color: self.ink, radius: self.radius)
                }
            }
            drag(p, shift: false)
        }
    }

    private var outline: UInt32 { fill == .solid ? paper : ink }
    private var interior: UInt32? { fill == .outline ? nil : paper }

    private func previewPolygon(_ vertices: [PixelPoint], closed: Bool = false) {
        guard var preview = before else { return }
        preview.polygon(vertices, color: closed ? outline : ink, size: stroke, fill: interior,
                        closed: closed, solid: fill == .solid)
        image = preview
    }

    func hover(_ p: PixelPoint) { cursor = p }

    private func growTextBox() {
        guard let draft = textDraft, let box = textInterior,
              case let .text(size) = draft.validate(in: self) else { return }
        let layout = CanvasTextLayout(family: draft.family, size: size, bold: draft.bold, italic: draft.italic)
        // Include the insertion point on a trailing empty line.
        let string = draft.text.hasSuffix("\n") ? draft.text + " " : draft.text
        let text = layout.attributed(string, color: .black)
        let available = CGSize(width: box.width - 2 * textInset, height: 32768)
        let measured = text.boundingRect(with: available, options: layout.options)
        let lines = ceil(measured.height / layout.lineHeight)
        let extra = lines - floor(box.height / layout.lineHeight)
        if extra > 0 {
            let height = min(box.height + extra * layout.lineHeight, CGFloat(image.height) - box.minY)
            textBox?.size.height = height + 1
        }
    }

    /// A tool change or a click outside the text box finishes one edit.
    /// Leave an invalid draft available for correction.
    @discardableResult
    func commitText() -> Bool {
        guard let draft = textDraft else { return true }
        if !draft.text.isEmpty {
            guard draft.validate(in: self).canApply else { return false }
            draft.apply(to: self)
        }
        textDraft = nil
        return true
    }

    func drag(_ position: PixelPoint, shift: Bool) {
        guard let base = before else { return }
        var p = clipped(position)
        if movingFrom == nil && (tool == .lasso || tool == .text || (tool.isShape && tool != .polygon)) {
            // Let the far boundary reach the outside of the final pixel.
            p = PixelPoint(max(0, min(position.x, image.width)), max(0, min(position.y, image.height)))
        }
        if let origin = movingFrom {
            selection?.origin = origin.offset(p.x - start.x, p.y - start.y)
            renderSelection()
            return
        }
        if shift && tool == .polygon, let vertex = points.last {
            p = p.constrained(from: vertex, line: true)
        } else if shift && (tool == .line || tool.isShape) {
            p = p.constrained(from: start, line: tool == .line)
        }
        switch tool {
        case .select, .lasso, .text:
            if tool == .lasso && p != points.last { points.append(p) }
            // Only the freehand trace retains earlier extrema as the pointer returns.
            let initial = CGRect(x: start.x, y: start.y, width: 1, height: 1)
            let area = tool == .lasso ? (marquee ?? initial) : initial
            marquee = area.union(CGRect(x: p.x, y: p.y, width: 1, height: 1))
        case .polygon:
            previewPolygon(points + [p])
        case .pencil, .brush:
            image.line(last, p, color: ink, size: tool == .pencil ? 1 : brush, tip: tool == .pencil ? .round : brushTip)
        case .eraser:
            image.line(last, p, color: background, size: eraser, tip: .square, replacing: secondary ? foreground : nil)
        case .spray:
            image.spray(at: p, color: ink, radius: radius)
        case .curve:
            guard let draft = curve else { return }
            var result = base
            if let end = draft.end {
                result.curve(draft.start, end, control: draft.firstBend ?? p,
                             control2: draft.firstBend == nil ? nil : p, color: ink, size: stroke)
                // The Windows pen omits the last thin pixel. Explicitly
                // clicked endpoints stay painted through both bends.
                if draft.input == .clicked { result[end.x, end.y] = ink }
            } else {
                if draft.input == .pressed && p != draft.start { curve?.input = .dragged }
                let anchor = draft.input == .pressed && p == draft.start && clickCurveEndpoints
                result.line(draft.start, p, color: ink, size: stroke, tip: .square,
                            includeEnd: anchor || draft.input == .clicked)
            }
            image = result
        case .line, .rectangle, .rounded, .ellipse:
            var result = base
            switch tool {
            case .rectangle, .rounded:
                result.rectangle(from: start, to: p, color: outline, size: stroke, fill: interior,
                                 radius: tool == .rounded ? 8 : 0)
            case .ellipse: result.ellipse(from: start, to: p, color: outline, size: stroke, fill: interior)
            default: result.line(start, p, color: ink, size: stroke)
            }
            image = result
        default: break
        }
        last = p
    }

    func up(_ p: PixelPoint, shift: Bool) {
        guard before != nil else { return }
        if last != p || movingFrom != nil || (tool == .polygon && shift) { drag(p, shift: shift) }
        if tool == .polygon {
            if points.count >= 3, let first = points.first,
               abs(last.x - first.x) <= 2 && abs(last.y - first.y) <= 2 {
                previewPolygon(points, closed: true)
                completeGesture()
            } else if points.last != last {
                points.append(last)
            } else if points.count == 1 {
                // A click without a first edge does not start a polygon.
                cancel()
            }
            return
        }
        if tool == .curve, let draft = curve {
            // Only a stationary first click waits for another endpoint.
            // A drag back to its origin deliberately starts a closed loop.
            if draft.end == nil && draft.input == .pressed && clickCurveEndpoints {
                curve?.input = .clicked
                return
            }
            if draft.end == nil { curve?.end = last; return }
            if draft.firstBend == nil { curve?.firstBend = last; return }
        }
        if tool == .text, let box = marquee {
            textOrigin = PixelPoint(Int(box.minX), Int(box.minY))
            textBox = CGRect(x: box.minX, y: box.minY,
                             width: min(max(26, box.width), CGFloat(image.width - textOrigin.x + 1)),
                             height: min(max(15, box.height), CGFloat(image.height - textOrigin.y + 1)))
            completeGesture()
            textDraft = DialogDraft(editor: self, dialog: .text)
            return
        }
        defer { completeGesture() }
        guard tool.isSelection, movingFrom == nil, let rect = marquee,
              rect.width > 1 || rect.height > 1 else { return }
        // Select includes both pointer pixels. A lasso traces a region boundary.
        let mask = tool == .lasso ? points : nil
        let inset = mask == nil ? 1 : 2
        let a = PixelPoint(Int(rect.minX), Int(rect.minY))
        let b = PixelPoint(Int(rect.maxX) - inset, Int(rect.maxY) - inset)
        guard b.x >= a.x, b.y >= a.y else { return }
        let content = image.cropped(a, b, mask: mask)
        guard mask == nil || content.pixels.contains(where: { $0 != 0 }) else { return }
        var underlay = image
        underlay.clear(a, b, color: background, mask: mask)
        selection = Selection(content: content, origin: a, underlay: underlay)
    }
}

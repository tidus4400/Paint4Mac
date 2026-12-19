import SwiftUI
import PaintCore

/// AppKit provides uncoalesced button identity, tracking and pixel-aligned drawing on Big Sur.
struct PixelCanvas: NSViewRepresentable {
    @ObservedObject var editor: Editor

    func makeNSView(context: Context) -> CanvasScrollView {
        let scroll = CanvasScrollView()
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.backgroundColor = .underPageBackgroundColor
        let paper = Paper(editor)
        scroll.documentView = paper
        editor.requestFocus = { [weak paper] in
            guard let paper, let window = paper.window else { return }
            if window.isMiniaturized { window.deminiaturize(nil) }
            window.makeKeyAndOrderFront(nil)
            paper.focusEditor()
        }
        return scroll
    }

    func updateNSView(_ scroll: CanvasScrollView, context: Context) {
        scroll.updatePaper()
    }
}

/// Keep scrolling and pinch input local to the canvas, including the space around the paper.
final class CanvasScrollView: NSScrollView {
    private var gestures = ZoomGestures()
    private var paper: Paper? { (documentView as? Paper) ?? (documentView as? LegacyPaperFrame)?.paper }

    private func configureFrame(for paper: Paper) {
        let legacy = paper.editor.legacyMode
        guard legacy != (documentView is LegacyPaperFrame) else { return }
        let origin = contentView.bounds.origin
        let focused = window?.firstResponder === paper
        documentView = nil
        paper.removeFromSuperview()
        backgroundColor = legacy ? NSColor(LegacyStyle.shadow) : .underPageBackgroundColor
        func scroller(_ rect: NSRect) -> NSScroller {
            guard legacy else { return NSScroller(frame: rect) }
            let bar = LegacyScroller(frame: rect)
            bar.canvas = self
            return bar
        }
        verticalScroller = scroller(NSRect(x: 0, y: 0, width: 16, height: 100))
        horizontalScroller = scroller(NSRect(x: 0, y: 0, width: 100, height: 16))
        scrollerStyle = legacy ? .legacy : NSScroller.preferredScrollerStyle
        if legacy {
            documentView = LegacyPaperFrame(paper: paper)
        } else {
            paper.setFrameOrigin(.zero)
            documentView = paper
        }
        documentView?.scroll(origin)
        if focused { paper.focusEditor() }
    }

    override func scrollWheel(with event: NSEvent) {
        guard let steps = gestures.wheel(delta: event.scrollingDeltaY,
                                        command: event.modifierFlags.contains(.command),
                                        precise: event.hasPreciseScrollingDeltas,
                                        inverted: event.isDirectionInvertedFromDevice,
                                        phase: event.phase, momentum: event.momentumPhase) else {
            super.scrollWheel(with: event)
            return
        }
        zoom(by: steps, at: event.locationInWindow)
    }

    override func magnify(with event: NSEvent) {
        pinch(event.magnification, phase: event.phase, at: event.locationInWindow)
    }

    func pinch(_ delta: CGFloat, phase: NSEvent.Phase, at location: NSPoint) {
        zoom(by: gestures.pinch(delta, phase: phase), at: location)
    }

    private func zoom(by steps: Int, at location: NSPoint) {
        guard steps != 0, let paper else { return }
        let editor = paper.editor
        let previous = editor.zoom
        let point = paper.convert(location, from: nil)
        editor.changeZoom(steps)
        guard previous != editor.zoom else { return }

        // Resize now so the next event sees the new coordinates even before SwiftUI updates.
        let ratio = CGFloat(editor.zoom) / CGFloat(previous)
        let origin = contentView.bounds.origin
        let x = min(max(point.x, 0), paper.bounds.width)
        let y = min(max(point.y, 0), paper.bounds.height)
        updatePaper()
        documentView?.scroll(NSPoint(x: max(0, origin.x + x * (ratio - 1)),
                                     y: max(0, origin.y + y * (ratio - 1))))
    }

    override func reflectScrolledClipView(_ clipView: NSClipView) {
        super.reflectScrolledClipView(clipView)
        paper?.updatePointerPreview()
    }

    func updatePaper() {
        guard let paper else { return }
        configureFrame(for: paper)
        let editor = paper.editor
        let size = NSSize(width: editor.image.width * editor.zoom, height: editor.image.height * editor.zoom)
        if paper.frame.size != size {
            paper.setFrameSize(size)
            (documentView as? LegacyPaperFrame)?.fitPaper()
            paper.needsDisplay = true
            if let anchor = editor.zoomAnchor {
                let viewport = contentView.bounds.size
                let x = CGFloat(anchor.x * editor.zoom) - viewport.width / 2
                let y = CGFloat(anchor.y * editor.zoom) - viewport.height / 2
                documentView?.scroll(NSPoint(x: max(0, x + paper.frame.minX), y: max(0, y + paper.frame.minY)))
                editor.zoomAnchor = nil
            }
        }
        paper.refresh()
        (documentView as? LegacyPaperFrame)?.updateHandles()
    }
}

/// The supplied rect can be a small, scrolled part of a very large drawing.
/// Anchor the grid to the bitmap origin, even for partial redraws.
struct PixelGrid: Shape {
    let scale: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard scale >= 4, !rect.isEmpty else { return path }
        for x in stride(from: floor(rect.minX / scale) * scale, through: rect.maxX, by: scale) {
            path.move(to: CGPoint(x: x, y: rect.minY))
            path.addLine(to: CGPoint(x: x, y: rect.maxY))
        }
        for y in stride(from: floor(rect.minY / scale) * scale, through: rect.maxY, by: scale) {
            path.move(to: CGPoint(x: rect.minX, y: y))
            path.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return path
    }
}

/// The insertion point, marked text and typing undo belong to AppKit. The
/// document changes only when the editor accepts the entire text box.
private final class CanvasTextView: NSTextView {
    var inkLayout: CanvasTextLayout?

    override func drawBackground(in rect: NSRect) {
        if drawsBackground, let paper = superview as? Paper, paper.editor.monochrome {
            CanvasGlyphs.drawTile(in: self, color: paper.editor.background)
        } else {
            super.drawBackground(in: rect)
        }
    }

    private let typingHistory = UndoManager()
    override var undoManager: UndoManager? { typingHistory }
    var underlined = false {
        didSet {
            guard underlined != oldValue else { return }
            let style = underlined ? NSUnderlineStyle.single.rawValue : 0
            typingAttributes[.underlineStyle] = style
            textStorage?.addAttribute(.underlineStyle, value: style, range: NSRange(location: 0, length: string.utf16.count))
        }
    }

    override func didChangeText() {
        super.didChangeText()
        guard let paper = superview as? Paper else { return }
        if !hasMarkedText(), let textStorage { inkLayout?.applySpacing(to: textStorage) }
        needsDisplay = true
        paper.editor.textDraft?.text = string
    }

    override func keyDown(with event: NSEvent) {
        guard let paper = superview as? Paper, !hasMarkedText() else {
            super.keyDown(with: event)
            return
        }
        if event.keyCode == 53 {
            paper.editor.cancel()
        } else if event.keyCode == 36 && event.modifierFlags.contains(.command) {
            paper.editor.commitText()
        } else {
            super.keyDown(with: event)
            return
        }
        paper.refresh()
    }
}

final class Paper: NSView {
    let editor: Editor
    private var tracking: NSTrackingArea?
    private var renderedRevision: UInt64?
    private var renderedGrid = false
    private var cursorTool: Tool?
    private var toolCursor: NSCursor = .crosshair
    private var pointerInWindow: NSPoint?
    private var preview: LegacyCursorPreview?
    private var selectionDragCursor: NSCursor?
    private var selectionMenuPending = false
    var presentSelectionMenu: (NSMenu, NSPoint, NSView) -> Void = { menu, location, view in
        menu.popUp(positioning: nil, at: location, in: view)
    }
    private var textView: CanvasTextView?
    private var textHandles: [TextBoxHandle] = []

    func focusEditor() {
        if let textView, editor.textDraft != nil { window?.makeFirstResponder(textView) }
        else { window?.makeFirstResponder(self) }
    }

    private func updateTextBox() {
        guard let draft = editor.textDraft, let box = editor.textInterior else {
            if let textView {
                if window?.firstResponder === textView { window?.makeFirstResponder(self) }
                textView.removeFromSuperview()
                self.textView = nil
                textHandles.forEach { $0.removeFromSuperview() }
                textHandles.removeAll()
            }
            return
        }
        let zoom = CGFloat(editor.zoom)
        let frame = box.applying(CGAffineTransform(scaleX: zoom, y: zoom))
        let view = textView ?? CanvasTextView(frame: frame)
        if textView == nil {
            view.isRichText = false
            view.allowsUndo = true
            view.isAutomaticQuoteSubstitutionEnabled = false
            view.isAutomaticDashSubstitutionEnabled = false
            view.isVerticallyResizable = false
            view.isHorizontallyResizable = false
            view.textContainer?.replaceLayoutManager(CanvasGlyphs())
            view.layoutManager?.usesFontLeading = false
            view.textContainer?.lineFragmentPadding = 0
            view.textContainer?.widthTracksTextView = false
            view.textContainer?.heightTracksTextView = false
            view.wantsLayer = true
            let border = editor.legacyMode ? NSColor(LegacyStyle.blue) : NSColor.controlAccentColor
            view.layer?.borderColor = border.cgColor
            view.string = draft.text
            view.setAccessibilityLabel("Text to insert")
            addSubview(view)
            textView = view
            for x in -1...1 {
                for y in -1...1 where x != 0 || y != 0 {
                    let handle = TextBoxHandle(horizontal: x, vertical: y, legacy: editor.legacyMode)
                    addSubview(handle)
                    textHandles.append(handle)
                }
            }
            focusEditor()
        }
        if view.frame != frame {
            view.frame = frame
            if editor.monochrome { view.needsDisplay = true }
        }
        // Scale the view, keeping the text container and font in canvas pixels.
        if view.bounds.size != box.size {
            view.setBoundsSize(box.size)
            view.needsDisplay = true
        }
        view.layer?.borderWidth = 1 / zoom
        for handle in textHandles { handle.place(around: frame, in: bounds) }
        let pixels = min(512, max(1, Int(draft.size) ?? 11))
        let layout = CanvasTextLayout(family: draft.family, size: pixels, bold: draft.bold,
                                      italic: draft.italic, reusing: view.inkLayout)
        if view.inkLayout?.font != layout.font {
            view.inkLayout = layout
            view.font = layout.font
            view.defaultParagraphStyle = layout.paragraph
            view.typingAttributes[.paragraphStyle] = layout.paragraph
            if let storage = view.textStorage { layout.applySpacing(to: storage) }
        }
        let inset = layout.inset(for: box.width)
        if view.textContainerInset != inset { view.textContainerInset = inset }
        let size = layout.available(width: box.width)
        if view.textContainer?.containerSize != size { view.textContainer?.containerSize = size }
        let ink = NSColor(editor.foreground.color)
        if view.textColor != ink { view.textColor = ink }
        view.underlined = draft.underline
        view.insertionPointColor = ink
        view.drawsBackground = editor.opaque
        view.backgroundColor = NSColor(editor.background.color)
    }

    @discardableResult
    func refresh() -> Bool {
        if window?.title != editor.title { window?.title = editor.title }
        let tool = editor.legacyMode ? editor.tool : nil
        if cursorTool != tool {
            cursorTool = tool
            toolCursor = tool.map { LegacyCursor.drawing(for: $0).makeCursor() } ?? .crosshair
            window?.invalidateCursorRects(for: self)
        }
        updateTextBox()
        if !editor.legacyMode { pointerInWindow = nil }
        if !editor.hasActiveGesture { selectionDragCursor = nil }
        updatePointerPreview()
        let grid = editor.grid && editor.zoom >= 4
        // Moving the pointer updates the status line without recopying the bitmap.
        if renderedRevision != editor.revision || grid != renderedGrid {
            renderedRevision = editor.revision
            renderedGrid = grid
            needsDisplay = true
            return true
        }
        return false
    }
    init(_ editor: Editor) {
        self.editor = editor
        super.init(frame: NSRect(x: 0, y: 0, width: editor.image.width, height: editor.image.height))
        // Newer AppKit versions include the surrounding handle margin in
        // visibleRect unless the bitmap explicitly clips to its own bounds.
        clipsToBounds = true
    }
    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { true }

    private struct SelectionHandle {
        let frame: CGRect
        let horizontal, vertical: Int
    }

    /// Use the same external rectangles for drawing and hit testing at every zoom.
    /// A narrow selection or an empty corner of a lasso stays clear of handles.
    private var selectionHandles: [SelectionHandle] {
        guard editor.tool.isSelection, editor.marquee == nil, let selection = editor.selection else { return [] }
        let scale = CGFloat(editor.zoom)
        let area = selection.bounds.applying(CGAffineTransform(scaleX: scale, y: scale))
        func spans(_ low: CGFloat, _ high: CGFloat) -> [(edge: Int, start: CGFloat, length: CGFloat)] {
            let side: CGFloat = 4
            let middle = min(side, high - low)
            return [(-1, low - side, side), (0, floor((low + high - middle) / 2), middle), (1, high, side)]
        }
        var handles: [SelectionHandle] = []
        for x in spans(area.minX, area.maxX) {
            for y in spans(area.minY, area.maxY) where x.edge != 0 || y.edge != 0 {
                let frame = CGRect(x: x.start, y: y.start, width: x.length, height: y.length)
                handles.append(SelectionHandle(frame: frame, horizontal: x.edge, vertical: y.edge))
            }
        }
        return handles
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        let scale = CGFloat(editor.zoom)
        c.saveGState()
        c.interpolationQuality = .none
        c.translateBy(x: 0, y: bounds.height)
        c.scaleBy(x: 1, y: -1)
        c.draw(editor.image.cgImage, in: bounds)
        c.restoreGState()
        // Stroke the SwiftUI paths in the same context as the bitmap so a scroll
        // or a zoom cannot temporarily separate the overlays from their pixels.
        c.saveGState()
        defer { c.restoreGState() }
        c.setShouldAntialias(false)
        c.setLineWidth(1)
        if editor.grid && scale >= 4 {
            c.setStrokeColor(NSColor.gray.withAlphaComponent(0.55).cgColor)
            c.addPath(PixelGrid(scale: scale).path(in: dirtyRect).cgPath)
            c.strokePath()
        }
        for handle in selectionHandles where handle.frame.intersects(dirtyRect) {
            c.setFillColor(NSColor.controlAccentColor.cgColor)
            c.fill(handle.frame)
            if handle.frame.width > 2 && handle.frame.height > 2 {
                c.setFillColor(NSColor.white.cgColor)
                c.fill(handle.frame.insetBy(dx: 1, dy: 1))
            }
        }
        let trace = editor.lassoTrace
        if let first = trace.first {
            func center(_ p: PixelPoint) -> CGPoint {
                CGPoint(x: (CGFloat(p.x) + 0.5) * scale, y: (CGFloat(p.y) + 0.5) * scale)
            }
            var line = Path()
            line.move(to: center(first))
            for point in trace.dropFirst() { line.addLine(to: center(point)) }
            stroke(line, in: c)
        } else if editor.marquee == nil, let selection = editor.selection, selection.hasMask {
            drawMask(selection, in: dirtyRect, context: c)
        } else if let area = editor.marquee ?? editor.selection?.bounds {
            let frame = area.applying(CGAffineTransform(scaleX: scale, y: scale)).insetBy(dx: 0.5, dy: 0.5)
            stroke(Path(frame), in: c)
        }
    }

    /// Paint the inside edge of each selected pixel. Anchor each four-point
    /// dash to the mask so a clipped redraw starts at the same place as a full one.
    private func drawMask(_ selection: Selection, in dirtyRect: CGRect, context: CGContext) {
        let zoom = editor.zoom
        let inverse = 1 / CGFloat(zoom)
        let visible = dirtyRect.applying(CGAffineTransform(scaleX: inverse, y: inverse))
            .intersection(selection.bounds)
        guard !visible.isEmpty else { return }
        let origin = selection.origin
        let mask = selection.content
        let columns = (Int(floor(visible.minX)) - origin.x)..<(Int(ceil(visible.maxX)) - origin.x)
        let rows = (Int(floor(visible.minY)) - origin.y)..<(Int(ceil(visible.maxY)) - origin.y)
        context.translateBy(x: CGFloat(origin.x * zoom), y: CGFloat(origin.y * zoom))
        var light = Path(), dark = Path()
        var segments = 0

        func edge(_ x: Int, _ y: Int, horizontal: Bool) {
            var position = horizontal ? x : y
            let end = position + zoom
            while position < end {
                let length = min(end - position, 4 - position % 4)
                let rect = horizontal ? CGRect(x: position, y: y, width: length, height: 1)
                                      : CGRect(x: x, y: position, width: 1, height: length)
                if position % 8 < 4 { dark.addRect(rect) } else { light.addRect(rect) }
                segments += 1
                position += length
            }
        }

        for y in rows {
            for x in columns where mask[x, y] != 0 {
                let left = x * zoom, top = y * zoom
                if mask[x, y - 1] == 0 { edge(left, top, horizontal: true) }
                if mask[x, y + 1] == 0 { edge(left, top + zoom - 1, horizontal: true) }
                if mask[x - 1, y] == 0 { edge(left, top, horizontal: false) }
                if mask[x + 1, y] == 0 { edge(left + zoom - 1, top, horizontal: false) }
            }
            // Bound temporary storage even for dense clipboard masks.
            if segments >= 8192 || y == rows.upperBound - 1 {
                context.setFillColor(NSColor.white.cgColor)
                context.addPath(light.cgPath)
                context.fillPath()
                context.setFillColor(NSColor.black.cgColor)
                context.addPath(dark.cgPath)
                context.fillPath()
                light = Path()
                dark = Path()
                segments = 0
            }
        }
    }

    private func stroke(_ path: Path, in context: CGContext) {
        let outline = path.cgPath
        context.setStrokeColor(NSColor.white.cgColor)
        context.addPath(outline)
        context.strokePath()
        context.setStrokeColor(NSColor.black.cgColor)
        context.setLineDash(phase: 0, lengths: [4, 4])
        context.addPath(outline)
        context.strokePath()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.inVisibleRect, .activeInKeyWindow, .mouseMoved,
                                                       .mouseEnteredAndExited, .cursorUpdate],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        let center = NotificationCenter.default
        center.removeObserver(self, name: NSWindow.didResignKeyNotification, object: window)
        endHover()
        if let newWindow {
            center.addObserver(self, selector: #selector(resignedKey(_:)),
                               name: NSWindow.didResignKeyNotification, object: newWindow)
        }
    }

    @objc private func resignedKey(_ notification: Notification) { endHover() }

    private func endHover() {
        pointerInWindow = nil
        preview?.removeFromSuperview()
        preview = nil
        if cursorTool == .eraser && NSCursor.current === toolCursor { NSCursor.arrow.set() }
    }

    // Keep the last location in window coordinates. Scrolling and pinching can
    // change the drawing pixel under a stationary mouse without a mouseMoved.
    func updatePointerPreview() {
        guard let pointerInWindow, visibleRect.contains(convert(pointerInWindow, from: nil)) else {
            endHover()
            return
        }
        let special = specialCursor(at: pointerInWindow)
        let cursor = special ?? toolCursor
        if NSCursor.current !== cursor { cursor.set() }
        guard special == nil, let mark = LegacyCursorPreview.Mark(editor) else {
            preview?.removeFromSuperview()
            preview = nil
            return
        }
        let view = preview ?? LegacyCursorPreview(frame: .zero)
        view.place(mark, at: pixel(at: pointerInWindow),
                   pointer: convert(pointerInWindow, from: nil), on: self)
        if preview == nil {
            preview = view
            view.wantsLayer = true
            addSubview(view)
        }
    }

    private func trackPointer(_ event: NSEvent) {
        pointerInWindow = event.locationInWindow
        updatePointerPreview()
    }

    override func mouseEntered(with event: NSEvent) {
        if editor.legacyMode { cursorUpdate(with: event) }
    }

    override func resetCursorRects() {
        addCursorRect(visibleRect, cursor: toolCursor)
    }

    private func textCursor(_ action: TextBoxAction) -> NSCursor {
        editor.legacyMode ? LegacyCursor.handle(action, text: true) : action.cursor
    }

    private func specialCursor(at windowPoint: NSPoint) -> NSCursor? {
        let location = convert(windowPoint, from: nil)
        if let action = editor.textDragAction ?? textAction(at: location) {
            return textCursor(action)
        }
        if textView?.frame.contains(location) == true { return .iBeam }
        guard editor.legacyMode, editor.tool.isSelection, let selection = editor.selection else { return nil }
        if editor.hasActiveGesture { return selectionDragCursor }
        if let handle = selectionHandles.first(where: { $0.frame.contains(location) }) {
            return LegacyCursor.handle(.resize(horizontal: handle.horizontal, vertical: handle.vertical), text: false)
        }
        return selection.contains(pixel(at: windowPoint)) ? LegacyCursor.handle(.move, text: false) : nil
    }

    override func cursorUpdate(with event: NSEvent) {
        if editor.legacyMode {
            trackPointer(event)
        } else {
            (specialCursor(at: event.locationInWindow) ?? toolCursor).set()
        }
    }

    private func pixel(at location: NSPoint) -> PixelPoint {
        let p = convert(location, from: nil), z = CGFloat(editor.zoom)
        return PixelPoint(Int(floor(p.x / z)), Int(floor(p.y / z)))
    }
    private func point(_ event: NSEvent) -> PixelPoint { pixel(at: event.locationInWindow) }

    override func mouseMoved(with event: NSEvent) {
        editor.hover(point(event))
        // Moving between grips need not leave the paper's tracking area.
        if textView != nil || editor.legacyMode { cursorUpdate(with: event) }
    }
    override func mouseExited(with event: NSEvent) {
        endHover()
        editor.cursor = nil
    }

    // Let Paper own the entire border or handle drag. Inside the box NSTextView
    // still receives clicks, text selection and insertion-point drags.
    override func hitTest(_ point: NSPoint) -> NSView? {
        let hit = super.hitTest(point)
        guard hit != nil, textView != nil else { return hit }
        let location = convert(point, from: superview)
        return editor.textDragAction != nil || textAction(at: location) != nil ? self : hit
    }

    override func mouseDown(with event: NSEvent) {
        let p = point(event)
        let right = event.type == .rightMouseDown || event.modifierFlags.contains(.control)
        if editor.textDraft != nil {
            if editor.hasActiveGesture {
                if right {
                    editor.cancel()
                    updateTextBox()
                    cursorUpdate(with: event)
                }
                return
            }
            let location = convert(event.locationInWindow, from: nil)
            if let action = textAction(at: location) {
                if !right {
                    editor.beginTextDrag(at: p, action: action)
                    textCursor(action).set()
                }
                focusEditor()
                return
            }
        }
        window?.makeFirstResponder(self)
        // An opposing press cancels the gesture already in progress.
        let canStartSelection = editor.tool.isSelection && !editor.hasActiveGesture
        selectionMenuPending = right && canStartSelection
        if !right && canStartSelection {
            if editor.legacyMode {
                selectionDragCursor = specialCursor(at: event.locationInWindow)
                selectionDragCursor?.set()
            }
            let location = convert(event.locationInWindow, from: nil)
            if let handle = selectionHandles.first(where: { $0.frame.contains(location) }) {
                editor.beginSelectionResize(at: p, horizontal: handle.horizontal, vertical: handle.vertical)
                return
            }
        }
        // Opening commands for a floating selection must not lift or stamp its pixels.
        if selectionMenuPending && editor.selection?.contains(p) == true { return }
        editor.down(p, right: right, option: event.modifierFlags.contains(.option),
                    clicks: event.clickCount, shift: event.modifierFlags.contains(.shift))
        if editor.legacyMode { trackPointer(event) }
        if editor.textDraft != nil { focusEditor() }
    }
    override func mouseDragged(with event: NSEvent) {
        autoscroll(with: event)
        let p = point(event)
        editor.cursor = p
        editor.drag(p, shift: event.modifierFlags.contains(.shift))
        if editor.legacyMode { trackPointer(event) }
        if let action = editor.textDragAction {
            updateTextBox()
            textCursor(action).set()
        }
    }
    override func mouseUp(with event: NSEvent) {
        let showMenu = selectionMenuPending
        selectionMenuPending = false
        selectionDragCursor = nil
        editor.up(point(event), shift: event.modifierFlags.contains(.shift))
        if editor.tool == .text {
            updateTextBox()
            cursorUpdate(with: event)
        } else if editor.legacyMode {
            cursorUpdate(with: event)
        }
        if showMenu && editor.tool.isSelection && editor.selection != nil && editor.canPresent {
            refresh()
            presentSelectionMenu(PaintMenu.selectionMenu(for: editor), convert(event.locationInWindow, from: nil), self)
        }
    }
    override func rightMouseDown(with event: NSEvent) { mouseDown(with: event) }
    override func rightMouseDragged(with event: NSEvent) { mouseDragged(with: event) }
    override func rightMouseUp(with event: NSEvent) { mouseUp(with: event) }

    private func textAction(at point: NSPoint) -> TextBoxAction? {
        guard let frame = textView?.frame else { return nil }
        // The hit areas can overlap on a single-line box or a very small canvas.
        func distance(_ handle: TextBoxHandle) -> CGFloat {
            hypot(point.x - handle.frame.midX, point.y - handle.frame.midY)
        }
        let grips = textHandles.filter { $0.frame.contains(point) }
        if let handle = grips.min(by: { distance($0) < distance($1) }) { return handle.action }
        // Most of the target lies outside the box to keep the first glyph
        // selectable. Use view points so the hit area stays constant at 800%.
        if frame.insetBy(dx: -4, dy: -4).contains(point) &&
            !frame.insetBy(dx: 2, dy: 2).contains(point) { return .move }
        return nil
    }

    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53:
            selectionMenuPending = false
            if editor.bitmapVisible { editor.bitmapVisible = false }
            else { editor.cancel() }
        case 51, 117: if editor.selection != nil { editor.clear() }
        case 36: editor.finish()
        default: super.keyDown(with: event)
        }
    }
}

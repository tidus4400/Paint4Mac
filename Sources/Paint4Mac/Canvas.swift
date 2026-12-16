import SwiftUI
import PaintCore

/// Ask before the window disappears so Cancel preserves the editor and its undo stack.
/// Forward other window events to the SwiftUI scene's original delegate.
private final class CloseGuard: NSObject, NSWindowDelegate {
    private let editor: Editor
    private weak var original: NSWindowDelegate?

    init(editor: Editor, original: NSWindowDelegate?) {
        self.editor = editor
        self.original = original
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        guard editor.mayDiscard(), original?.windowShouldClose?(sender) ?? true else { return false }
        // The last window also triggers applicationShouldTerminate.
        editor.saved = editor.image
        return true
    }

    override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || original?.responds(to: selector) == true
    }

    override func forwardingTarget(for selector: Selector!) -> Any? {
        original?.responds(to: selector) == true ? original : super.forwardingTarget(for: selector)
    }
}

/// AppKit provides uncoalesced button identity, tracking and pixel-aligned drawing on Big Sur.
struct PixelCanvas: NSViewRepresentable {
    @ObservedObject var editor: Editor

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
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
            window.makeFirstResponder(paper)
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let paper = scroll.documentView as? Paper else { return }
        let size = NSSize(width: editor.image.width * editor.zoom, height: editor.image.height * editor.zoom)
        if paper.frame.size != size {
            paper.setFrameSize(size)
            paper.needsDisplay = true
            if let anchor = editor.zoomAnchor {
                let viewport = scroll.contentView.bounds.size
                let x = CGFloat(anchor.x * editor.zoom) - viewport.width / 2
                let y = CGFloat(anchor.y * editor.zoom) - viewport.height / 2
                paper.scroll(NSPoint(x: max(0, x), y: max(0, y)))
                editor.zoomAnchor = nil
            }
        }
        paper.refresh()
    }
}

final class Paper: NSView {
    let editor: Editor
    private var tracking: NSTrackingArea?
    private var renderedRevision: UInt64?
    private var renderedGrid = false
    private var renderedMarquee: CGRect?

    func refresh() {
        protectWindow()
        let grid = editor.grid && editor.zoom >= 4
        let box = editor.marquee ?? editor.selection?.bounds
        // Moving the pointer updates the status line without recopying the bitmap.
        if renderedRevision != editor.revision || grid != renderedGrid || box != renderedMarquee {
            renderedRevision = editor.revision
            renderedGrid = grid
            renderedMarquee = box
            needsDisplay = true
        }
    }
    private var closeGuard: CloseGuard?
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // On Big Sur SwiftUI assigns its delegate after attaching the content view.
        DispatchQueue.main.async { [weak self] in self?.protectWindow() }
    }

    private func protectWindow() {
        guard let window, !(window.delegate is CloseGuard) else { return }
        let guardDelegate = CloseGuard(editor: editor, original: window.delegate)
        closeGuard = guardDelegate
        window.delegate = guardDelegate
    }
    init(_ editor: Editor) {
        self.editor = editor
        super.init(frame: NSRect(x: 0, y: 0, width: editor.image.width, height: editor.image.height))
    }
    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override var isOpaque: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        let scale = CGFloat(editor.zoom)
        c.saveGState()
        c.interpolationQuality = .none
        c.translateBy(x: 0, y: bounds.height)
        c.scaleBy(x: 1, y: -1)
        c.draw(editor.image.cgImage, in: bounds)
        c.restoreGState()
        c.setShouldAntialias(false)
        if editor.grid && scale >= 4 {
            c.setStrokeColor(NSColor.gray.withAlphaComponent(0.55).cgColor)
            c.setLineWidth(1)
            for x in stride(from: floor(dirtyRect.minX / scale) * scale, through: dirtyRect.maxX, by: scale) {
                c.move(to: CGPoint(x: x, y: dirtyRect.minY))
                c.addLine(to: CGPoint(x: x, y: dirtyRect.maxY))
            }
            for y in stride(from: floor(dirtyRect.minY / scale) * scale, through: dirtyRect.maxY, by: scale) {
                c.move(to: CGPoint(x: dirtyRect.minX, y: y))
                c.addLine(to: CGPoint(x: dirtyRect.maxX, y: y))
            }
            c.strokePath()
        }
        if let area = editor.marquee ?? editor.selection?.bounds {
            let frame = area.applying(CGAffineTransform(scaleX: scale, y: scale)).insetBy(dx: 0.5, dy: 0.5)
            c.setStrokeColor(NSColor.white.cgColor)
            c.stroke(frame)
            c.setStrokeColor(NSColor.black.cgColor)
            c.setLineDash(phase: 0, lengths: [4, 4])
            c.stroke(frame)
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.inVisibleRect, .activeInKeyWindow, .mouseMoved, .mouseEnteredAndExited],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        tracking = area
    }

    override func resetCursorRects() { addCursorRect(visibleRect, cursor: .crosshair) }
    private func point(_ event: NSEvent) -> PixelPoint {
        let p = convert(event.locationInWindow, from: nil), z = CGFloat(editor.zoom)
        return PixelPoint(Int(floor(p.x / z)), Int(floor(p.y / z)))
    }
    override func mouseMoved(with event: NSEvent) { editor.hover(point(event)) }
    override func mouseExited(with event: NSEvent) { editor.cursor = nil }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        editor.down(point(event), right: event.type == .rightMouseDown || event.modifierFlags.contains(.control),
                    option: event.modifierFlags.contains(.option), clicks: event.clickCount)
    }
    override func mouseDragged(with event: NSEvent) {
        autoscroll(with: event)
        let p = point(event)
        editor.cursor = p
        editor.drag(p, shift: event.modifierFlags.contains(.shift))
    }
    override func mouseUp(with event: NSEvent) { editor.up(point(event), shift: event.modifierFlags.contains(.shift)) }
    override func rightMouseDown(with event: NSEvent) { mouseDown(with: event) }
    override func rightMouseDragged(with event: NSEvent) { mouseDragged(with: event) }
    override func rightMouseUp(with event: NSEvent) { mouseUp(with: event) }
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 53:
            if editor.bitmapVisible { editor.bitmapVisible = false }
            else { editor.cancel() }
        case 51, 117: if editor.selection != nil { editor.clear() }
        case 36: editor.finish()
        default: super.keyDown(with: event)
        }
    }
}

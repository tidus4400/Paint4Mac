import AppKit

/// AppKit still owns the clip view, the thumb position and continuous scrolling.
/// Reserve a square at each end for the old single-step arrow controls.
final class LegacyScroller: NSScroller {
    // Scrollers are siblings of the clip view, outside the document hierarchy
    // searched by NSView.enclosingScrollView.
    weak var canvas: CanvasScrollView?
    override class func scrollerWidth(for controlSize: NSControl.ControlSize, scrollerStyle: NSScroller.Style) -> CGFloat { 16 }

    private var vertical: Bool { bounds.height > bounds.width }
    private var side: CGFloat { min(bounds.width, bounds.height) }
    private var length: CGFloat { max(bounds.width, bounds.height) }
    private var pressed: CGFloat = 0
    private var repeatStep: Timer?

    private func segment(_ offset: CGFloat, _ size: CGFloat) -> NSRect {
        vertical ? NSRect(x: 0, y: offset, width: side, height: size)
                 : NSRect(x: offset, y: 0, width: size, height: side)
    }

    override func rect(for part: NSScroller.Part) -> NSRect {
        let span = max(0, length - 2 * side)
        let thumb = min(span, max(side, floor(span * knobProportion)))
        let offset = floor((span - thumb) * CGFloat(doubleValue))
        switch part {
        case .knobSlot: return segment(side, span)
        case .knob: return segment(side + offset, thumb)
        case .decrementPage: return segment(side, offset)
        case .incrementPage: return segment(side + offset + thumb, span - offset - thumb)
        default: return .zero
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let silver = NSColor(LegacyStyle.face)
        let gray = NSColor(LegacyStyle.shadow)
        func button(_ rect: NSRect, down: Bool = false) {
            NSColor.black.setFill()
            rect.fill()
            if !down {
                NSColor.white.setFill()
                NSRect(x: rect.minX, y: rect.minY, width: rect.width - 1, height: rect.height - 1).fill()
            }
            gray.setFill()
            rect.insetBy(dx: 1, dy: 1).fill()
            silver.setFill()
            rect.insetBy(dx: 2, dy: 2).fill()
        }
        if let context = NSGraphicsContext.current?.cgContext {
            context.interpolationQuality = .none
            context.draw(LegacyStyle.tile, in: CGRect(x: 0, y: 0, width: 2, height: 2), byTiling: true)
        }
        button(rect(for: .knob))
        for direction: CGFloat in [-1, 1] {
            let rect = segment(direction < 0 ? 0 : length - side, side)
            button(rect, down: pressed == direction)
            NSColor.black.setFill()
            let delta: CGFloat = pressed == direction ? 1 : 0
            let x = floor(rect.midX) + delta, y = floor(rect.midY) + delta
            for i: CGFloat in [0, 1, 2, 3] {
                let step = (1 - i) * direction
                let strip = vertical ? NSRect(x: x - i, y: y + step, width: 2 * i + 1, height: 1)
                                     : NSRect(x: x + step, y: y - i, width: 1, height: 2 * i + 1)
                strip.fill()
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let distance = vertical ? point.y : point.x
        guard distance < side || distance >= length - side else {
            super.mouseDown(with: event)
            return
        }
        pressed = distance < side ? -1 : 1
        needsDisplay = true
        scrollByLine()
        repeatStep?.invalidate()
        let timer = Timer(timeInterval: 0.06, target: self, selector: #selector(step), userInfo: nil, repeats: true)
        timer.fireDate = Date(timeIntervalSinceNow: 0.35)
        RunLoop.main.add(timer, forMode: .common)
        repeatStep = timer
    }

    @objc private func step() {
        guard window?.isKeyWindow == true else { stop(); return }
        scrollByLine()
    }

    private func scrollByLine() {
        guard let canvas else { return }
        var position = canvas.contentView.bounds.origin
        if vertical { position.y += pressed * max(1, canvas.verticalLineScroll) }
        else { position.x += pressed * max(1, canvas.horizontalLineScroll) }
        canvas.documentView?.scroll(position)
    }

    override func mouseUp(with event: NSEvent) { stop() }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil { stop() }
        super.viewWillMove(toWindow: newWindow)
    }

    private func stop() {
        repeatStep?.invalidate()
        repeatStep = nil
        pressed = 0
        needsDisplay = true
    }
}

import AppKit
import PaintCore

/// The live text container, line growth and bitmap all use drawing pixels.
struct CanvasTextLayout {
    let font: NSFont
    let paragraph: NSParagraphStyle
    let lineHeight: CGFloat

    init(family: String, size: Int, bold: Bool, italic: Bool, reusing current: CanvasTextLayout? = nil) {
        let resolved = DialogDraft.textFont(family: family, size: CGFloat(size), bold: bold, italic: italic)
        if let current, current.font == resolved {
            self = current
            return
        }
        font = resolved
        let native = NSLayoutManager().defaultLineHeight(for: font)
        // The measured 11 and 21 pixel Arial samples advance by 14 and 24.
        // Allow taller fonts to keep their natural line height.
        lineHeight = max(native, CGFloat(size + 3))
        let style = NSMutableParagraphStyle()
        let body = NSAttributedString(string: " ", attributes: [.font: font])
        let height = body.boundingRect(with: CGSize(width: 32768, height: 32768),
                                       options: .usesLineFragmentOrigin).height
        style.lineSpacing = max(0, lineHeight - height)
        paragraph = style
    }

    func inset(for width: CGFloat) -> CGSize {
        // Larger fonts already supply the extra pixel of leading.
        let padding = max(0, 1 - font.leading.rounded())
        return CGSize(width: min(1 + padding, floor((width - 1) / 2)), height: padding)
    }

    func available(width: CGFloat) -> CGSize {
        CGSize(width: width - 2 * inset(for: width).width, height: 32768)
    }

    /// Round each Latin advance separately. Rounding accumulated fractional
    /// positions can close the gap between adjacent hard-edged letters.
    /// Keep native shaping for composed characters and other scripts.
    func applySpacing(to text: NSMutableAttributedString) {
        let all = NSRange(location: 0, length: text.length)
        text.beginEditing()
        defer { text.endEditing() }
        text.addAttribute(.paragraphStyle, value: paragraph, range: all)
        text.removeAttribute(.kern, range: all)
        // An oversized paste can stay editable for correction. The extra space
        // accounts for measuring the caret after a final newline.
        guard text.length <= DialogDraft.textLimit + 1 else { return }
        var spacing = [Character: CGFloat]()
        var offset = 0
        for character in text.string {
            defer { offset += character.utf16.count }
            guard character.utf16.count == 1, let scalar = character.unicodeScalars.first,
                  (0x20...0x7e).contains(scalar.value) || (0xa0...0x24f).contains(scalar.value) else { continue }
            if spacing[character] == nil {
                let width = NSAttributedString(string: String(character), attributes: [.font: font]).size().width
                spacing[character] = max(1, width.rounded()) - width
            }
            if let kern = spacing[character] {
                text.addAttribute(.kern, value: kern, range: NSRange(location: offset, length: 1))
            }
        }
    }

    func typeset(_ string: String, width: CGFloat, color: NSColor = .black, underline: Bool = false) -> Block {
        var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        if underline { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
        let storage = NSTextStorage(string: string, attributes: attributes)
        applySpacing(to: storage)
        return Block(storage: storage, size: available(width: width), inset: inset(for: width))
    }

    /// Keep storage alive while measuring or drawing with its layout manager.
    /// NSString drawing can choose different word breaks from NSTextView.
    final class Block {
        private let storage: NSTextStorage
        private let manager = NSLayoutManager()
        private let container: NSTextContainer
        private let inset: CGSize

        init(storage: NSTextStorage, size: CGSize, inset: CGSize) {
            self.storage = storage
            self.inset = inset
            container = NSTextContainer(size: size)
            container.lineFragmentPadding = 0
            manager.usesFontLeading = false
            storage.addLayoutManager(manager)
            manager.addTextContainer(container)
            manager.ensureLayout(for: container)
        }

        var height: CGFloat { manager.usedRect(for: container).height }

        func draw(in context: CGContext, box: CGRect) {
            context.clip(to: box)
            CanvasTextLayout.withPixels(in: context, topLeft: CGPoint(x: box.minX, y: box.maxY)) {
                manager.drawGlyphs(forGlyphRange: manager.glyphRange(for: container),
                                   at: CGPoint(x: inset.width, y: inset.height))
            }
        }
    }

    /// TextKit draws from the top left. Both contexts use one sample per drawing pixel.
    static func withPixels(in context: CGContext, topLeft: CGPoint, draw: () -> Void) {
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        context.translateBy(x: topLeft.x, y: topLeft.y)
        context.scaleBy(x: 1, y: -1)
        context.setAllowsAntialiasing(false)
        context.setAllowsFontSmoothing(false)
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
        draw()
    }
}

/// Leave selection backgrounds and the insertion point to TextKit.
final class CanvasGlyphs: NSLayoutManager {
    override func drawGlyphs(forGlyphRange glyphsToShow: NSRange, at origin: NSPoint) {
        guard let view = firstTextView, !view.hasMarkedText() else {
            super.drawGlyphs(forGlyphRange: glyphsToShow, at: origin)
            return
        }
        Self.drawTile(in: view) {
            super.drawGlyphs(forGlyphRange: glyphsToShow, at: origin)
        }
    }

    /// Rasterize just the invalidated area, at one sample per drawing pixel
    /// regardless of the zoom or backing scale.
    static func drawTile(in view: NSTextView, color: UInt32 = 0, draw: () -> Void = {}) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        let tile = view.bounds.intersection(context.boundingBoxOfClipPath).integral
        guard !tile.isEmpty, Bitmap.isValidSize(width: Int(tile.width), height: Int(tile.height)) else { return }
        var ink = Bitmap(width: Int(tile.width), height: Int(tile.height), color: color)
        ink.draw { pixels in
            CanvasTextLayout.withPixels(in: pixels, topLeft: CGPoint(x: -tile.minX, y: tile.maxY), draw: draw)
        }
        if let paper = view.superview as? Paper, paper.editor.monochrome {
            let anchor = paper.editor.textOrigin
            ink.makeMonochrome(patterned: true, origin: anchor.offset(Int(tile.minX), Int(tile.minY)))
        }
        context.saveGState()
        context.interpolationQuality = .none
        context.translateBy(x: tile.minX, y: tile.maxY)
        context.scaleBy(x: 1, y: -1)
        context.draw(ink.cgImage, in: CGRect(origin: .zero, size: tile.size))
        context.restoreGState()
    }
}

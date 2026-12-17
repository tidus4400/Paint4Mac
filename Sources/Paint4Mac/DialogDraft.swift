import SwiftUI
import PaintCore

/// Drawings have pixel dimensions only. Use a fixed 96 pixels per inch for
/// physical units, independent of the display scale and current zoom.
enum CanvasUnit: String, CaseIterable {
    case pixels = "Pixels", inches = "Inches", centimeters = "Centimeters"

    var symbol: String {
        switch self {
        case .pixels: return "px"
        case .inches: return "in"
        case .centimeters: return "cm"
        }
    }

    private var unitsPerInch: Double { self == .inches ? 1 : 2.54 }

    func pixels(from text: String) -> Int? {
        if self == .pixels { return Int(text) }
        let decimal = text.replacingOccurrences(of: ",", with: ".")
        guard let value = Double(decimal) else { return nil }
        let result = (value * 96 / unitsPerInch).rounded()
        guard (1...32768).contains(result) else { return nil }
        return Int(result)
    }

    func display(_ pixels: Int) -> String {
        if self == .pixels { return String(pixels) }
        // Four decimal places give less than 0.005 px error on a round trip.
        let value = Double(pixels) * unitsPerInch / 96
        return String((value * 10000).rounded() / 10000)
    }
}

/// Edits stay in the sheet or live text box until the user accepts a valid draft.
struct DialogDraft {
    let dialog: Dialog
    var text = ""
    var family = "Helvetica"
    var size = "11"
    var bold = false
    var italic = false
    var width: String
    var height: String
    private(set) var unit = CanvasUnit.pixels
    var monochrome: Bool
    var horizontal = "100"
    var vertical = "100"
    var degrees = "0"
    var skewAcross = true
    var swatch: Color

    static func textFont(family: String, size: CGFloat, bold: Bool, italic: Bool) -> NSFont {
        let manager = NSFontManager.shared
        var font = manager.font(withFamily: family, traits: [], weight: 5, size: size)
            ?? NSFont(name: family, size: size) ?? NSFont.systemFont(ofSize: size)
        if bold { font = manager.convert(font, toHaveTrait: .boldFontMask) }
        if italic { font = manager.convert(font, toHaveTrait: .italicFontMask) }
        return font
    }

    init(editor: Editor, dialog: Dialog) {
        self.dialog = dialog
        if dialog == .text && NSFontManager.shared.availableFontFamilies.contains("Arial") { family = "Arial" }
        width = String(editor.image.width)
        height = String(editor.image.height)
        monochrome = editor.monochrome
        let index = editor.colorIndex
        let color = editor.palette.indices.contains(index) ? editor.palette[index] : editor.foreground
        swatch = color.color
    }

    private var dimensions: (width: Int, height: Int)? {
        guard let w = unit.pixels(from: width), let h = unit.pixels(from: height),
              Bitmap.isValidSize(width: w, height: h) else { return nil }
        return (w, h)
    }

    mutating func changeUnit(to next: CanvasUnit) {
        guard next != unit, let dimensions else { return }
        width = next.display(dimensions.width)
        height = next.display(dimensions.height)
        unit = next
    }

    struct Transform {
        let width, height, dx, dy, outputWidth, outputHeight: Int
    }

    // The preview and the applied edit use the same validated dimensions.
    enum Input {
        case unavailable(String?)
        case text(size: Int)
        case attributes(width: Int, height: Int)
        case transform(Transform)
        case swatch(index: Int)

        var problem: String? {
            if case .unavailable(let message) = self { return message }
            return nil
        }

        var canApply: Bool {
            if case .unavailable = self { return false }
            return true
        }
    }

    func validate(in editor: Editor) -> Input {
        let limit = "Use 1–32,768 pixels per side and at most 33,554,432 pixels in total."
        switch dialog {
        case .text:
            guard let size = Int(size), (1...512).contains(size) else {
                return .unavailable("Use a font size from 1 to 512.")
            }
            guard text.utf16.count <= 4096 else { return .unavailable("Insert a shorter block of text.") }
            return text.isEmpty ? .unavailable(nil) : .text(size: size)
        case .attributes:
            guard let dimensions else { return .unavailable(limit) }
            return .attributes(width: dimensions.width, height: dimensions.height)
        case .transform:
            guard let x = Int(horizontal), (1...500).contains(x),
                  let y = Int(vertical), (1...500).contains(y),
                  let angle = Int(degrees), (0...89).contains(angle) else {
                return .unavailable("Use whole numbers from 1 to 500% for stretch and 0 to 89° for skew.")
            }
            let target = editor.selection?.content ?? editor.image
            let w = max(1, (target.width * x + 50) / 100)
            let h = max(1, (target.height * y + 50) / 100)
            let slope = tan(Double(angle) * .pi / 180)
            let extra = Int((Double(skewAcross ? h : w) * slope).rounded())
            let outputWidth = skewAcross ? w + extra : w
            let outputHeight = skewAcross ? h : h + extra
            guard Bitmap.isValidSize(width: w, height: h),
                  Bitmap.isValidSize(width: outputWidth, height: outputHeight) else { return .unavailable(limit) }
            return .transform(Transform(width: w, height: h, dx: skewAcross ? angle : 0,
                                        dy: skewAcross ? 0 : angle, outputWidth: outputWidth, outputHeight: outputHeight))
        case .swatch:
            guard !editor.monochrome else { return .unavailable("Black-and-white patterns are fixed.") }
            guard editor.palette.indices.contains(editor.colorIndex) else {
                return .unavailable("Select a palette color first.")
            }
            return .swatch(index: editor.colorIndex)
        }
    }

    func apply(to editor: Editor) {
        switch validate(in: editor) {
        case .unavailable: return
        case .text(let size):
            editor.addText(text, family: family, size: size, bold: bold, italic: italic)
        case .attributes(let width, let height):
            editor.setAttributes(width: width, height: height, monochrome: monochrome)
        case .transform(let plan):
            let target = editor.selection?.content ?? editor.image
            let paper: UInt32 = editor.selection == nil ? editor.background : 0
            let scaled = target.width == plan.width && target.height == plan.height
                ? target : target.stretched(width: plan.width, height: plan.height)
            guard let result = scaled.skewed(horizontal: plan.dx, vertical: plan.dy, color: paper) else { return }
            editor.transform { _ in result }
        case .swatch(let index):
            let rgb = UInt32(rgb: swatch)
            editor.palette[index] = rgb
            editor.foreground = rgb
        }
        editor.dialog = nil
    }
}

/// The text tool reports both pointer pixels. The editable interior and the
/// opaque paper stop just before the right and lower edges.
struct CanvasTextLayout {
    let font: NSFont
    let paragraph: NSParagraphStyle
    let lineHeight: CGFloat
    let options: NSString.DrawingOptions = [.usesLineFragmentOrigin]

    init(family: String, size: Int, bold: Bool, italic: Bool, zoom: Int = 1) {
        font = DialogDraft.textFont(family: family, size: CGFloat(size * zoom), bold: bold, italic: italic)
        let native = NSLayoutManager().defaultLineHeight(for: font)
        // The default 8 pt sample advances by 14 drawing pixels per line.
        lineHeight = max(native, ceil(CGFloat(size) * 1.25) * CGFloat(zoom))
        let style = NSMutableParagraphStyle()
        style.lineSpacing = lineHeight - native
        paragraph = style
    }

    func attributed(_ string: String, color: NSColor) -> NSAttributedString {
        NSAttributedString(string: string, attributes: [
            .font: font, .foregroundColor: color, .paragraphStyle: paragraph
        ])
    }
}

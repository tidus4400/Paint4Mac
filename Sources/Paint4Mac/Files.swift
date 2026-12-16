import AppKit
import UniformTypeIdentifiers
import ImageIO
import PaintCore

extension Bitmap {
    private static let format = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!

    var cgImage: CGImage {
        let bytes = pixels.withUnsafeBytes { Data($0) }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: Self.space, bitmapInfo: CGBitmapInfo(rawValue: Self.format),
                       provider: CGDataProvider(data: bytes as CFData)!, decode: nil, shouldInterpolate: false,
                       intent: .defaultIntent)!
    }

    mutating func draw(_ body: (CGContext) -> Void) {
        let w = width, h = height
        pixels.withUnsafeMutableBytes { bytes in
            guard let c = CGContext(data: bytes.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                    bytesPerRow: w * 4, space: Self.space, bitmapInfo: Self.format) else { return }
            body(c)
        }
    }

    init?(cg: CGImage) {
        guard Bitmap.isValidSize(width: cg.width, height: cg.height) else { return nil }
        self.init(width: cg.width, height: cg.height)
        draw { $0.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height)) }
    }

    init?(file: URL) {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = properties[kCGImagePropertyPixelWidth] as? Int,
              let h = properties[kCGImagePropertyPixelHeight] as? Int,
              Bitmap.isValidSize(width: w, height: h),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        self.init(cg: cg)
    }

    var nsImage: NSImage {
        NSImage(cgImage: cgImage, size: NSSize(width: width, height: height))
    }
}

extension Editor {
    func warn(_ message: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.runModal()
    }

    func mayDiscard() -> Bool {
        guard dirty else { return true }
        let alert = NSAlert()
        alert.messageText = "Save changes to “\(url?.lastPathComponent ?? "Untitled")”?"
        alert.informativeText = "Closing without saving will discard your changes."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Don’t Save")
        switch alert.runModal() {
        case .alertFirstButtonReturn: return save()
        case .alertThirdButtonReturn: return true
        default: return false
        }
    }

    func newImage() {
        guard mayDiscard() else { return }
        reset(Bitmap(width: image.width, height: image.height))
    }

    func open(_ location: URL? = nil, paste: Bool = false) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.bmp, .png]
        panel.prompt = paste ? "Insert" : "Open"
        guard let file = location ?? (panel.runModal() == .OK ? panel.url : nil) else { return }
        guard paste || mayDiscard() else { return }
        guard let bitmap = Bitmap(file: file) else {
            warn("This file is unreadable or larger than 32 megapixels.")
            return
        }
        if paste { insert(bitmap) }
        else {
            reset(bitmap, url: file)
            NSDocumentController.shared.noteNewRecentDocumentURL(file)
        }
    }

    @discardableResult
    func save(as saveAs: Bool = false, selectionOnly: Bool = false) -> Bool {
        var bitmap = image
        if selectionOnly {
            guard let selection else { return false }
            bitmap = Bitmap(width: selection.content.width, height: selection.content.height, color: background)
            bitmap.paste(selection.content, at: PixelPoint(0, 0))
        }
        var file = url
        var outputDepth = depth
        if saveAs || file == nil || selectionOnly {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.bmp, .png]
            panel.nameFieldStringValue = selectionOnly ? "Selection.bmp" : url?.lastPathComponent ?? "Untitled.bmp"
            panel.isExtensionHidden = false
            let picker = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 265, height: 28))
            picker.addItems(withTitles: ["BMP • Monochrome", "BMP • 16 colors", "BMP • 256 colors", "BMP • 24-bit color"])
            picker.selectItem(at: BMPDepth.allCases.firstIndex(of: depth) ?? 3)
            panel.accessoryView = picker
            panel.message = "Use .bmp with the color depth below, or .png for lossless PNG."
            guard panel.runModal() == .OK else { return false }
            file = panel.url
            outputDepth = BMPDepth.allCases[picker.indexOfSelectedItem]
        }
        guard let file else { return false }
        do {
            let data: Data
            if file.pathExtension.lowercased() == "png" {
                guard let png = NSBitmapImageRep(cgImage: bitmap.cgImage).representation(using: .png, properties: [:])
                else { warn("Could not encode the image."); return false }
                data = png
            } else {
                guard file.pathExtension.lowercased() == "bmp" else { warn("Choose a .bmp or .png file."); return false }
                data = bitmap.bmpData(depth: outputDepth)
                if outputDepth != .trueColor {
                    let alert = NSAlert()
                    alert.messageText = "Save with a limited palette?"
                    alert.informativeText = "The saved file may use fewer colors than your drawing."
                    alert.addButton(withTitle: "Save")
                    alert.addButton(withTitle: "Cancel")
                    guard alert.runModal() == .alertFirstButtonReturn else { return false }
                }
            }
            try data.write(to: file, options: .atomic)
            if !selectionOnly {
                saved = bitmap
                url = file
                depth = outputDepth
                NSDocumentController.shared.noteNewRecentDocumentURL(file)
            }
            return true
        } catch { warn(error.localizedDescription); return false }
    }

    func copy(cut: Bool = false) {
        guard let selection else { return }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if pasteboard.writeObjects([selection.content.nsImage]), cut { clear() }
    }

    func paste() {
        guard let value = NSImage(pasteboard: .general),
              let cg = value.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let bitmap = Bitmap(cg: cg) else { warn("Copy a bitmap before pasting."); return }
        insert(bitmap)
    }

    func printImage() {
        let view = NSImageView(frame: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        view.image = image.nsImage
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.horizontalPagination = .fit
        info.verticalPagination = .fit
        NSPrintOperation(view: view, printInfo: info).run()
    }

    func addText(_ string: String, family: String, size: Int, bold: Bool, italic: Bool) {
        let old = image
        var font = NSFont(name: family, size: CGFloat(size)) ?? NSFont.systemFont(ofSize: CGFloat(size))
        if bold { font = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask) }
        if italic { font = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask) }
        let label = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: textInk.nativeColor])
        let options: NSString.DrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        let available = CGSize(width: image.width - textOrigin.x, height: 32768)
        let size = label.boundingRect(with: available, options: options).size
        let rect = CGRect(x: CGFloat(textOrigin.x), y: CGFloat(image.height - textOrigin.y) - ceil(size.height),
                          width: ceil(size.width), height: ceil(size.height))
        image.draw { context in
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            if self.opaque {
                context.setFillColor(self.textPaper.nativeColor.cgColor)
                context.fill(rect)
            }
            label.draw(with: rect, options: options)
            NSGraphicsContext.restoreGraphicsState()
        }
        record(old)
    }
}

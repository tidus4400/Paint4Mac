import AppKit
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

    init?(cg: CGImage, preserveMask: Bool = false) {
        guard Bitmap.isValidSize(width: cg.width, height: cg.height) else { return nil }
        self.init(width: cg.width, height: cg.height, color: preserveMask ? 0 : .max)
        draw { $0.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height)) }
        // Keep clear clipboard pixels outside the selection. As with opened files,
        // composite partially transparent colors over white using premultiplied RGB.
        if preserveMask {
            for i in pixels.indices {
                let alpha = pixels[i] >> 24
                if alpha > 0 && alpha < 255 { pixels[i] += (255 - alpha) * 0x01010101 }
            }
        }
    }

    init?(file: URL) {
        if file.pathExtension.lowercased() == "pcx" {
            guard let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
                  size <= 257 * 1024 * 1024,
                  let bytes = try? Data(contentsOf: file, options: .mappedIfSafe) else { return nil }
            self.init(pcx: bytes)
            return
        }
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = properties[kCGImagePropertyPixelWidth] as? Int,
              let h = properties[kCGImagePropertyPixelHeight] as? Int,
              Bitmap.isValidSize(width: w, height: h),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        self.init(cg: cg)
    }

    /// A one-bit bitmap may have a colored palette. Keep those colors intact.
    func sourceDepth(_ file: URL) -> BMPDepth {
        guard file.pathExtension.lowercased() == "bmp",
              let handle = try? FileHandle(forReadingFrom: file) else { return .trueColor }
        defer { try? handle.close() }
        guard let header = try? handle.read(upToCount: 30), header.count == 30,
              header[28] == 1, header[29] == 0,
              pixels.allSatisfy({ $0 == 0xff000000 || $0 == 0xffffffff }) else { return .trueColor }
        return .monochrome
    }

    var nsImage: NSImage {
        NSImage(cgImage: cgImage, size: NSSize(width: width, height: height))
    }
}

extension Editor {
    func warn(_ message: String) { warning = EditorWarning(message: message) }

    func mayDiscard() -> Bool {
        guard canPresent else { return false }
        guard dirty else { return true }
        switch files.confirmChanges(url?.lastPathComponent ?? "Untitled") {
        case .save: return save()
        case .discard: return true
        case .cancel: return false
        }
    }

    @discardableResult
    func openExternal(_ file: URL) -> Bool {
        guard file.isFileURL, canPresent else { return false }
        defer { requestFocus?() }
        // Finder can send the same URL again. Keep edits, selection, and undo.
        if url?.standardizedFileURL != file.standardizedFileURL {
            return open(file)
        }
        return true
    }

    func newImage() {
        guard mayDiscard() else { return }
        reset(Bitmap(width: image.width, height: image.height))
    }

    @discardableResult
    func open(_ file: URL, paste: Bool = false) -> Bool {
        guard canPresent else { return false }
        guard let bitmap = Bitmap(file: file) else {
            warn("This file is unreadable or larger than 32 megapixels.")
            return false
        }
        if paste { insert(bitmap); return true }
        let changingUnsavedDrawing = dirty
        guard mayDiscard() else { return false }
        // A Save As from the discard prompt can have just written this path.
        if changingUnsavedDrawing, url?.standardizedFileURL == file.standardizedFileURL && !dirty,
           let updated = Bitmap(file: file) {
            reset(updated, url: file, depth: updated.sourceDepth(file))
        } else {
            reset(bitmap, url: file, depth: bitmap.sourceDepth(file))
        }
        files.recordRecent(file)
        return true
    }

    @discardableResult
    func save(as saveAs: Bool = false, selectionOnly: Bool = false) -> Bool {
        guard canPresent else { return false }
        var bitmap = image
        if selectionOnly {
            guard let selection else { return false }
            bitmap = Bitmap(width: selection.content.width, height: selection.content.height, color: background)
            bitmap.paste(selection.content, at: PixelPoint(0, 0))
        }
        var file = url
        var outputDepth = depth
        let imported = file?.pathExtension.lowercased() == "pcx"
        if saveAs || file == nil || selectionOnly || imported {
            let suggested = imported ? url?.deletingPathExtension().appendingPathExtension("bmp") : url
            let name = selectionOnly ? "Selection.bmp" : suggested?.lastPathComponent ?? "Untitled.bmp"
            guard let destination = files.chooseDestination(name, depth) else { return false }
            (file, outputDepth) = destination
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
                guard outputDepth == .trueColor || (monochrome && outputDepth == .monochrome) || files.confirmPalette() else { return false }
            }
            // The import panel's access ended after reading the image.
            try files.withFileAccess(to: file) {
                try data.write(to: file, options: .atomic)
            }
            if !selectionOnly {
                saved = bitmap
                url = file
                depth = outputDepth
                files.recordRecent(file)
            }
            return true
        } catch { warn(error.localizedDescription); return false }
    }

    func copy(cut: Bool = false, to pasteboard: NSPasteboard = .general) {
        guard let selection else { return }
        pasteboard.clearContents()
        if pasteboard.writeObjects([selection.content.nsImage]), cut { clear() }
    }

    func paste(from pasteboard: NSPasteboard = .general) {
        guard let value = NSImage(pasteboard: pasteboard),
              let cg = value.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let bitmap = Bitmap(cg: cg, preserveMask: true) else { warn("Copy a bitmap before pasting."); return }
        guard bitmap.pixels.contains(where: { $0 != 0 }) else {
            warn("The clipboard image is fully transparent.")
            return
        }
        insert(bitmap)
    }

    func printOperation(preview: Bool) -> NSPrintOperation {
        let view = NSImageView(frame: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        view.image = image.nsImage
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.horizontalPagination = .fit
        info.verticalPagination = .fit
        let operation = NSPrintOperation(view: view, printInfo: info)
        if preview { operation.printPanel.options.insert(.showsPreview) }
        return operation
    }

    func printImage(preview: Bool = false) {
        printOperation(preview: preview).run()
    }

    func addText(_ string: String, family: String, size: Int, bold: Bool, italic: Bool, underline: Bool = false) {
        let old = image
        let top = CGFloat(image.height - textOrigin.y)
        let ink = NSColor(foreground.color)
        let paper = opaque ? NSColor(background.color).cgColor : nil
        if let interior = textInterior {
            let layout = CanvasTextLayout(family: family, size: size, bold: bold, italic: italic)
            let block = layout.typeset(string, width: interior.width, color: ink, underline: underline)
            let box = CGRect(x: interior.minX, y: top - interior.height, width: interior.width, height: interior.height)
            image.draw { context in
                if let paper {
                    context.setFillColor(paper)
                    context.fill(box)
                }
                block.draw(in: context, box: box)
            }
        } else {
            // The Option-click sheet inserts a free-standing, smoothed label.
            let font = DialogDraft.textFont(family: family, size: CGFloat(size), bold: bold, italic: italic)
            let style = NSMutableParagraphStyle()
            style.lineSpacing = max(0, ceil(CGFloat(size) * 1.25) - NSLayoutManager().defaultLineHeight(for: font))
            var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: ink, .paragraphStyle: style]
            if underline { attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            let label = NSAttributedString(string: string, attributes: attributes)
            let available = CGSize(width: image.width - textOrigin.x, height: 32768)
            let measured = label.boundingRect(with: available, options: .usesLineFragmentOrigin).size
            let rect = CGRect(x: CGFloat(textOrigin.x), y: top - ceil(measured.height),
                              width: ceil(measured.width), height: ceil(measured.height))
            image.draw { context in
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
                if let paper {
                    context.setFillColor(paper)
                    context.fill(rect)
                }
                label.draw(with: rect, options: .usesLineFragmentOrigin)
                NSGraphicsContext.restoreGraphicsState()
            }
        }
        record(old)
    }
}

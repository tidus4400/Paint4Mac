import AppKit
import CryptoKit
import PaintCore

/// Capture one display and its installer together so both refer to the same
/// screen even if focus changes while the PNG is being prepared.
struct WallpaperTarget {
    let width: Int
    let height: Int
    let directory: URL
    let install: (URL) throws -> Void

    static func active() throws -> WallpaperTarget? {
        guard let screen = NSApp?.keyWindow?.screen ?? NSScreen.main else { return nil }
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
        let scale = screen.backingScaleFactor
        let width = Int((screen.frame.width * scale).rounded())
        let height = Int((screen.frame.height * scale).rounded())
        return WallpaperTarget(width: width, height: height,
                               directory: support.appendingPathComponent("Paint4Mac/Wallpapers", isDirectory: true)) { url in
            try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: [
                .imageScaling: NSImageScaling.scaleProportionallyUpOrDown.rawValue, .allowClipping: false
            ])
        }
    }

    /// Keep a drawing pixel at one display pixel. The desktop image API has
    /// no tile option, so compose the whole display before handing it to macOS.
    func render(_ source: Bitmap, tiled: Bool, background: UInt32) -> Bitmap? {
        guard Bitmap.isValidSize(width: width, height: height) else { return nil }
        var result = Bitmap(width: width, height: height, color: background)
        if tiled {
            for y in 0..<height {
                let row = (y % source.height) * source.width
                for x in 0..<width {
                    result.pixels[y * width + x] = source.pixels[row + x % source.width]
                }
            }
        } else {
            result.paste(source, at: PixelPoint((width - source.width) / 2, (height - source.height) / 2))
        }
        return result
    }

    /// macOS can keep using this URL after the original drawing moves. Different
    /// images get distinct names so changing one desktop leaves others intact.
    func installPNG(_ data: Data) throws {
        let manager = FileManager.default
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        let name = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let url = directory.appendingPathComponent(name + ".png")
        let existing = manager.fileExists(atPath: url.path)
        if !existing { try data.write(to: url, options: .atomic) }
        do { try install(url) }
        catch {
            if !existing { try? manager.removeItem(at: url) }
            throw error
        }
    }
}

extension Editor {
    var canSetWallpaper: Bool {
        guard let url, url.isFileURL, dialog == nil else { return false }
        return ["bmp", "png"].contains(url.pathExtension.lowercased()) && !dirty
    }

    func setWallpaper(tiled: Bool, target: () throws -> WallpaperTarget? = WallpaperTarget.active) {
        guard canSetWallpaper, let url else {
            files.warn("Save the drawing as a BMP or PNG before setting the wallpaper.")
            return
        }
        guard let drawing = Bitmap(file: url) else {
            files.warn("The saved drawing could not be read.")
            return
        }
        do {
            guard let display = try target() else { files.warn("No active display is available."); return }
            guard let image = display.render(drawing, tiled: tiled, background: background) else {
                files.warn("The display exceeds the supported bitmap dimensions.")
                return
            }
            guard let data = NSBitmapImageRep(cgImage: image.cgImage).representation(using: .png, properties: [:]) else {
                files.warn("Could not encode the wallpaper.")
                return
            }
            try display.installPNG(data)
        } catch { files.warn(error.localizedDescription) }
    }
}

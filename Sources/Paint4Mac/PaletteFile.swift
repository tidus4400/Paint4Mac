import AppKit
import UniformTypeIdentifiers

/// Windows RIFF PAL, simple RGB form. Skip unrelated word-aligned RIFF chunks.
enum PaletteFile {
    static func decode(_ data: Data) -> [UInt32]? {
        let bytes = [UInt8](data)
        func word(_ i: Int) -> Int { Int(bytes[i]) | Int(bytes[i + 1]) << 8 }
        func length(_ i: Int) -> Int { word(i) | word(i + 2) << 16 }
        guard bytes.count >= 24, bytes[0..<4].elementsEqual("RIFF".utf8),
              bytes[8..<12].elementsEqual("PAL ".utf8), length(4) == bytes.count - 8 else { return nil }
        var start = 12
        while start + 8 <= bytes.count {
            let size = length(start + 4)
            let offset = start + 8
            guard offset + size <= bytes.count else { return nil }
            if bytes[start..<start + 4].elementsEqual("data".utf8) {
                guard size >= 4, word(offset) == 0x0300 else { return nil }
                let count = word(offset + 2)
                guard (1...256).contains(count), size == 4 + count * 4 else { return nil }
                var colors: [UInt32] = []
                for i in 0..<count {
                    let p = offset + 4 + i * 4
                    let r = UInt32(bytes[p]), g = UInt32(bytes[p + 1]), b = UInt32(bytes[p + 2])
                    colors.append(0xff000000 | (r << 16) | (g << 8) | b)
                }
                return colors
            }
            start = offset + size + size % 2
        }
        return nil
    }

    static func encode(_ palette: [UInt32]) -> Data {
        precondition((1...256).contains(palette.count))
        var bytes = Data("RIFF".utf8)
        func append(_ value: Int, bytes count: Int) {
            for i in 0..<count { bytes.append(UInt8(truncatingIfNeeded: value >> (8 * i))) }
        }
        append(16 + palette.count * 4, bytes: 4)
        bytes.append(contentsOf: "PAL data".utf8)
        append(4 + palette.count * 4, bytes: 4)
        append(0x0300, bytes: 2)
        append(palette.count, bytes: 2)
        for rgb in palette {
            bytes.append(UInt8(truncatingIfNeeded: rgb >> 16))
            bytes.append(UInt8(truncatingIfNeeded: rgb >> 8))
            bytes.append(UInt8(truncatingIfNeeded: rgb))
            bytes.append(0)
        }
        return bytes
    }
}

extension Editor {
    func loadPalette(from location: URL? = nil) {
        guard !monochrome else { return }
        let url: URL
        if let location { url = location }
        else {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [UTType(filenameExtension: "pal") ?? .data]
            panel.message = "Load up to 28 colors from a Windows palette."
            guard panel.runModal() == .OK, let file = panel.url else { return }
            url = file
        }
        do {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            guard let data = try handle.read(upToCount: 1024 * 1024),
                  let colors = PaletteFile.decode(data) else {
                warn("Choose a Windows RIFF palette (.pal) with 1 to 256 colors.")
                return
            }
            for (index, color) in colors.prefix(palette.count).enumerated() { palette[index] = color }
        } catch { warn(error.localizedDescription) }
    }

    func savePalette(to location: URL? = nil) {
        let url: URL
        if let location { url = location }
        else {
            let panel = NSSavePanel()
            panel.allowedContentTypes = [UTType(filenameExtension: "pal") ?? .data]
            panel.nameFieldStringValue = "Colors.pal"
            guard panel.runModal() == .OK, let file = panel.url else { return }
            url = file
        }
        do { try PaletteFile.encode(swatches).write(to: url, options: .atomic) }
        catch { warn(error.localizedDescription) }
    }
}

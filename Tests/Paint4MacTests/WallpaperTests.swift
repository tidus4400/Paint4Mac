import AppKit
import PaintCore
import XCTest
@testable import Paint4Mac

/// Every operation supplies a fake display. These tests never contact NSWorkspace.
final class WallpaperTests: XCTestCase {
    private let a: UInt32 = 0xFFFF0000
    private let b: UInt32 = 0xFF00FF00
    private let c: UInt32 = 0xFF0000FF
    private let d: UInt32 = 0xFFFFFFFF
    private let paper: UInt32 = 0xFF123456
    private var directory: URL!
    private var e: Editor!
    private var warnings = [String]()
    private var installs = [URL]()
    private var wallpaperFolder: URL { directory.appendingPathComponent("Wallpapers", isDirectory: true) }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        let source = directory.appendingPathComponent("Original.BMP")
        var image = Bitmap(width: 2, height: 2)
        image.pixels = [a, b, c, d]
        try image.bmpData().write(to: source)
        e = Editor()
        e.reset(image, url: source)
        e.background = paper
        e.files.warn = { [unowned self] in self.warnings.append($0) }
    }

    override func tearDownWithError() throws {
        e = nil
        try FileManager.default.removeItem(at: directory)
    }

    private func display(width: Int = 5, height: Int = 4) -> WallpaperTarget {
        WallpaperTarget(width: width, height: height, directory: wallpaperFolder) { [unowned self] url in
            self.installs.append(url)
        }
    }

    func testCenterPreservesPixelsAndFillsUnevenMargins() throws {
        let image = try XCTUnwrap(display().render(e.image, tiled: false, background: paper))
        XCTAssertEqual(image.pixels, [
            paper, paper, paper, paper, paper,
            paper, a, b, paper, paper,
            paper, c, d, paper, paper,
            paper, paper, paper, paper, paper
        ])
    }

    func testCenterClipsOversizedImageWithoutScaling() throws {
        var big = Bitmap(width: 4, height: 4)
        big.paste(e.image, at: .init(1, 1))
        let target = display(width: 2, height: 2)
        XCTAssertEqual(target.render(big, tiled: false, background: paper), e.image)
        XCTAssertNil(display(width: 0).render(big, tiled: true, background: paper))
    }

    func testTilingClipsPartialRepeatsAtRightAndBottom() throws {
        let target = display(width: 5, height: 3)
        let image = try XCTUnwrap(target.render(e.image, tiled: true, background: paper))
        XCTAssertEqual(image.pixels, [
            a, b, a, b, a,
            c, d, c, d, c,
            a, b, a, b, a
        ])
    }

    func testInstallerReceivesDistinctStablePNGsIndependentOfOriginal() throws {
        let original = try XCTUnwrap(e.url)
        let source = try Data(contentsOf: original)
        for tiled in [false, true, true] {
            e.setWallpaper(tiled: tiled, target: { self.display() })
        }
        XCTAssertTrue(warnings.isEmpty)
        guard installs.count == 3 else { return XCTFail("Expected three installs") }
        XCTAssertNotEqual(installs[0], installs[1])
        XCTAssertEqual(installs[1], installs[2])
        XCTAssertEqual(try Data(contentsOf: original), source)
        XCTAssertEqual(e.url, original)
        XCTAssertFalse(e.dirty)
        XCTAssertTrue(e.past.isEmpty)
        try FileManager.default.removeItem(at: original)
        for (i, url) in installs.enumerated() {
            XCTAssertEqual(url.pathExtension, "png")
            XCTAssertEqual(url.deletingLastPathComponent().path, wallpaperFolder.path)
            let stored = try XCTUnwrap(Bitmap(file: url))
            XCTAssertEqual(stored, display().render(e.image, tiled: i > 0, background: paper))
        }
    }

    func testWallpaperUsesSavedPNGAndOnlyAcceptsCleanLocalDocuments() throws {
        let png = directory.appendingPathComponent("Picture.pNg")
        let data = try XCTUnwrap(NSBitmapImageRep(cgImage: e.image.cgImage).representation(using: .png, properties: [:]))
        try data.write(to: png)
        e.url = png
        XCTAssertTrue(e.canSetWallpaper)
        e.setWallpaper(tiled: true, target: { self.display() })
        XCTAssertEqual(installs.count, 1)
        XCTAssertTrue(warnings.isEmpty)

        e.dialog = .attributes
        XCTAssertFalse(e.canSetWallpaper)
        e.dialog = nil
        e.image[0, 0] = paper
        XCTAssertFalse(e.canSetWallpaper)
        e.image = e.saved
        for url in [nil, directory.appendingPathComponent("Drawing.pcx"), URL(string: "https://example.org/a.bmp")] {
            e.url = url
            XCTAssertFalse(e.canSetWallpaper)
            e.setWallpaper(tiled: true, target: { XCTFail("Invalid document reached the display"); return nil })
        }
        XCTAssertEqual(warnings.count, 3)
        XCTAssertEqual(installs.count, 1)
    }

    func testMissingSourceAndUnavailableOrOversizedScreenWarnWithoutInstallation() {
        e.setWallpaper(tiled: false, target: { nil })
        e.setWallpaper(tiled: true, target: { self.display(width: 32769) })
        e.url = directory.appendingPathComponent("Gone.png")
        e.setWallpaper(tiled: false, target: { self.display() })
        XCTAssertEqual(warnings.count, 3)
        XCTAssertTrue(installs.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: wallpaperFolder.path))
    }

    func testInstallerFailureRemovesOnlyNewOutputAndReportsError() throws {
        e.setWallpaper(tiled: false, target: { self.display() })
        let previous = try XCTUnwrap(installs.first)
        let rejected = WallpaperTarget(width: 5, height: 4, directory: wallpaperFolder) { _ in
            throw NSError(domain: "WallpaperTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "Denied"])
        }
        e.setWallpaper(tiled: true, target: { rejected })
        e.setWallpaper(tiled: false, target: { rejected })
        XCTAssertEqual(warnings, ["Denied", "Denied"])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: wallpaperFolder.path), [previous.lastPathComponent])
    }
}

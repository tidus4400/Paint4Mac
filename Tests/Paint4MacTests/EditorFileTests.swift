import AppKit
import XCTest
import PaintCore
@testable import Paint4Mac

final class EditorFileTests: XCTestCase {
    private let white: UInt32 = 0xffffffff, black: UInt32 = 0xff000000
    private let red: UInt32 = 0xffff0000, green: UInt32 = 0xff00ff00, blue: UInt32 = 0xff0000ff

    private func editor() -> Editor {
        let e = Editor()
        e.files.recordRecent = { _ in }
        e.files.warn = { XCTFail($0) }
        e.files.confirmChanges = { _ in XCTFail("Unexpected discard prompt"); return .cancel }
        e.files.chooseSource = { _ in XCTFail("Unexpected open panel"); return nil }
        e.files.chooseDestination = { _, _ in XCTFail("Unexpected save panel"); return nil }
        e.files.confirmPasteSize = { XCTFail("Unexpected resize prompt"); return .cancel }
        e.files.confirmPalette = { XCTFail("Unexpected palette prompt"); return false }
        return e
    }

    private func fixture(_ name: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        addTeardownBlock { try FileManager.default.removeItem(at: dir) }
        return dir.appendingPathComponent(name)
    }

    private var corners: Bitmap {
        var bitmap = Bitmap(width: 5, height: 3)
        bitmap[0, 0] = red
        bitmap[4, 0] = green
        bitmap[0, 2] = blue
        bitmap[4, 2] = black
        return bitmap
    }

    func testSaveToExistingDestinationReopensWithExactPixelsAndCorrectHistory() throws {
        for ext in ["BMP", "png"] {
            let file = try fixture("Odd width.\(ext)")
            let e = editor()
            e.reset(corners, url: file)
            e.click(2, 1)
            XCTAssertTrue(e.dirty)
            XCTAssertEqual(e.title, file.lastPathComponent + " — Edited")
            XCTAssertTrue(e.save())
            let saved = e.image
            XCTAssertFalse(e.dirty)
            XCTAssertEqual(e.title, file.lastPathComponent)
            let data = try Data(contentsOf: file)
            if ext == "BMP" {
                XCTAssertEqual(Array(data.prefix(2)), [0x42, 0x4d])
                XCTAssertEqual(data[28], 24)
            } else {
                XCTAssertEqual(Array(data.prefix(4)), [0x89, 0x50, 0x4e, 0x47])
            }
            e.undo()
            XCTAssertTrue(e.dirty)
            XCTAssertEqual(e.image, corners)
            e.redo()
            XCTAssertFalse(e.dirty)
            let reopened = editor()
            reopened.open(file)
            XCTAssertEqual(reopened.image, saved)
            XCTAssertEqual(reopened.url, file)
            XCTAssertFalse(reopened.dirty)
            XCTAssertTrue(reopened.past.isEmpty)
        }
    }

    func testOpeningEachSupportedBMPDepthDecodesOrientationAndReplacesHistory() throws {
        let file = try fixture("depth.bmp")
        let e = editor()
        for depth in BMPDepth.allCases {
            var source = corners
            if depth == .monochrome {
                source = Bitmap(width: 5, height: 3)
                source[4, 0] = black
                source[0, 2] = black
            }
            try source.bmpData(depth: depth).write(to: file)
            e.foreground = blue
            e.click(2, 1)
            e.undo()
            XCTAssertFalse(e.future.isEmpty)
            e.zoom = 8
            e.grid = true
            e.selectAll()
            e.open(file)
            XCTAssertEqual(e.image, source)
            XCTAssertNil(e.selection)
            XCTAssertFalse(e.grid)
            XCTAssertEqual(e.zoom, 1)
            XCTAssertTrue(e.future.isEmpty)
            XCTAssertFalse(e.dirty)
            e.choose(.pencil)
        }
    }

    func testNewImageKeepsToolAndDimensionsButResetsDocumentAndView() throws {
        let e = editor()
        e.reset(corners, url: try fixture("old.bmp"), depth: .indexed)
        e.choose(.brush)
        e.zoom = 6
        e.grid = true
        e.newImage()
        XCTAssertEqual(e.image, Bitmap(width: 5, height: 3))
        XCTAssertEqual(e.tool, .brush)
        XCTAssertEqual(e.title, "Untitled")
        XCTAssertNil(e.url)
        XCTAssertEqual(e.depth, .trueColor)
        XCTAssertFalse(e.grid)
        XCTAssertEqual(e.zoom, 1)
        XCTAssertFalse(e.dirty)
    }

    func testPasteFromFilePreservesUnsavedEditsAndDestinationURL() throws {
        let source = try fixture("stamp.bmp")
        let destination = try fixture("drawing.png")
        try corners.bmpData().write(to: source)
        let e = editor()
        e.reset(Bitmap(width: 12, height: 8, color: green), url: destination)
        e.click(9, 6)
        let edited = e.image
        e.open(source, paste: true)
        XCTAssertEqual(e.url, destination)
        XCTAssertEqual(e.selection?.content, corners)
        XCTAssertEqual(e.image[0, 0], red)
        XCTAssertEqual(e.image[0, 2], blue)
        XCTAssertEqual(e.image[2, 1], green, "White background remains transparent")
        XCTAssertEqual(e.image[9, 6], black)
        e.undo()
        XCTAssertEqual(e.image, edited)
        XCTAssertTrue(e.dirty)
        e.undo()
        XCTAssertFalse(e.dirty)
    }

    func testTransparentPNGFlattensToWhiteAndInvalidImageFailsDecoding() throws {
        let file = try fixture("transparent.png")
        var pixels = Bitmap(width: 2, height: 2, color: 0)
        pixels[1, 0] = blue
        pixels[0, 1] = red
        let png = try XCTUnwrap(NSBitmapImageRep(cgImage: pixels.cgImage).representation(using: .png, properties: [:]))
        try png.write(to: file)
        let decoded = try XCTUnwrap(Bitmap(file: file))
        XCTAssertEqual(decoded.pixels, [white, blue, red, white])
        try Data("invalid bitmap".utf8).write(to: file)
        XCTAssertNil(Bitmap(file: file))
    }

    func testCutCopyAndPasteWithPrivatePasteboard() throws {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let source = editor()
        source.reset(corners)
        source.selectAll()
        source.copy(to: board)
        XCTAssertTrue(board.canReadObject(forClasses: [NSImage.self], options: nil))
        XCTAssertFalse(source.dirty)
        XCTAssertEqual(source.selection?.content, corners)
        source.copy(cut: true, to: board)
        XCTAssertEqual(source.image, Bitmap(width: 5, height: 3))
        XCTAssertNil(source.selection)
        source.undo()
        XCTAssertEqual(source.image, corners)

        let destination = editor()
        let blank = Bitmap(width: 20, height: 20)
        destination.reset(blank)
        destination.paste(from: board)
        let pasted = try XCTUnwrap(destination.selection)
        XCTAssertEqual(pasted.content, corners)
        XCTAssertEqual(destination.image[4, 2], black)
        destination.undo()
        XCTAssertEqual(destination.image, blank)
    }

    func testInvalidClipboardLeavesDocumentAndHistoryIntact() {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.clearContents()
        board.setString("plain text", forType: .string)
        let e = editor()
        e.reset(corners)
        var warnings: [String] = []
        e.files.warn = { warnings.append($0) }
        e.copy(cut: true, to: board)
        XCTAssertEqual(board.string(forType: .string), "plain text")
        e.paste(from: board)
        XCTAssertEqual(warnings.count, 1)
        XCTAssertEqual(e.image, corners)
        XCTAssertTrue(e.past.isEmpty)
    }
}

import AppKit
import XCTest
import PaintCore
@testable import Paint4Mac

final class CompatibilityTests: XCTestCase {
    private func fixture(_ name: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
        addTeardownBlock { try FileManager.default.removeItem(at: dir) }
        return dir.appendingPathComponent(name)
    }

    private func documentEvent(_ urls: [URL]) -> NSAppleEventDescriptor {
        let event = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass),
            eventID: AEEventID(kAEOpenDocuments), targetDescriptor: nil,
            returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        let list = NSAppleEventDescriptor.list()
        for (index, url) in urls.enumerated() {
            list.insert(NSAppleEventDescriptor(fileURL: url), at: index + 1)
        }
        event.setParam(list, forKeyword: AEKeyword(keyDirectObject))
        return event
    }

    func testNativeOpenDocumentEventReusesOneEditorAndStopsAfterCancel() throws {
        let delegate = AppDelegate()
        let editor = delegate.editor
        let a = try fixture("first.bmp"), b = try fixture("second.bmp")
        let first = Bitmap(width: 17, height: 23)
        try first.bmpData().write(to: a)
        try Bitmap(width: 5, height: 4).bmpData().write(to: b)
        let reply = NSAppleEventDescriptor.null()
        var recent = [URL]()
        editor.files.recordRecent = { recent.append($0) }
        editor.files.warn = { XCTFail($0) }
        delegate.openDocuments(documentEvent([]), reply: reply)
        delegate.openDocuments(documentEvent([a, a]), reply: reply)
        XCTAssertEqual(editor.image, first)
        XCTAssertEqual(recent.map(\.lastPathComponent), ["first.bmp"])
        editor.click(1, 1)
        var prompts = 0
        editor.files.confirmChanges = { _ in prompts += 1; return .cancel }
        delegate.openDocuments(documentEvent([b, b]), reply: reply)
        XCTAssertEqual(prompts, 1)
        XCTAssertTrue(editor.dirty)
        XCTAssertEqual(editor.past, [first])
        editor.files.confirmChanges = { _ in .discard }
        delegate.openDocuments(documentEvent([b]), reply: reply)
        XCTAssertTrue(delegate.editor === editor)
        XCTAssertEqual(editor.image.width, 5)
        XCTAssertFalse(editor.dirty)
    }

    func testPCXImportSuggestsBMPAndCannotOverwriteSource() throws {
        var pcx = Data(repeating: 0, count: 128)
        pcx[0] = 10; pcx[1] = 5; pcx[2] = 1; pcx[3] = 8; pcx[8] = 1
        pcx[65] = 3; pcx[66] = 2
        pcx.append(contentsOf: [3, 8, 14, 42, 16, 43])
        let source = try fixture("Sketch.PCX")
        let destination = source.deletingPathExtension().appendingPathExtension("bmp")
        try pcx.write(to: source)
        let e = Editor()
        e.files.recordRecent = { _ in }
        e.files.warn = { XCTFail($0) }
        XCTAssertTrue(e.openExternal(source))
        XCTAssertEqual(e.image.pixels, [0xff030e10, 0xff082a2b])
        e.click(0, 0)
        e.files.chooseDestination = { name, depth in
            XCTAssertEqual(name, "Sketch.bmp")
            return (destination, depth)
        }
        XCTAssertTrue(e.save())
        XCTAssertEqual(try Data(contentsOf: source), pcx)
        XCTAssertEqual(e.url, destination)
        XCTAssertEqual(Bitmap(file: destination), e.image)
    }

    func testBlackAndWhiteDrawingPatternAndUndoAcrossModeChanges() throws {
        let e = Editor()
        let blank = Bitmap(width: 8, height: 8)
        e.reset(blank, depth: .sixteen)
        let colors = e.swatches
        e.setAttributes(width: 8, height: 8, monochrome: true)
        XCTAssertTrue(e.dirty)
        XCTAssertEqual(e.depth, .monochrome)
        XCTAssertEqual(Set(e.swatches).count, 28)
        XCTAssertEqual(e.swatches[0], 0xff000000)
        XCTAssertEqual(e.swatches[14], 0xffffffff)
        e.choose(.bucket)
        e.foreground = 0xff808080
        e.click(0, 0)
        let patterned = e.image
        XCTAssertEqual(patterned.pixels.filter { $0 == 0xff000000 }.count, 32)
        XCTAssertEqual(patterned.pixels.filter { $0 == 0xffffffff }.count, 32)
        e.undo()
        XCTAssertTrue(e.monochrome)
        XCTAssertEqual(e.image, blank)
        e.undo()
        XCTAssertFalse(e.monochrome)
        XCTAssertFalse(e.dirty)
        XCTAssertEqual(e.depth, .sixteen)
        XCTAssertEqual(e.swatches, colors)
        e.redo()
        e.redo()
        XCTAssertEqual(e.image, patterned)
        let output = try fixture("gray.bmp")
        e.files.recordRecent = { _ in }
        e.files.chooseDestination = { _, depth in (output, depth) }
        e.files.confirmPalette = { XCTFail("Already monochrome"); return false }
        XCTAssertTrue(e.save())
        XCTAssertEqual(try Data(contentsOf: output)[28], 1)
        e.newImage()
        XCTAssertFalse(e.monochrome)
        XCTAssertTrue(e.open(output))
        XCTAssertTrue(e.monochrome)
        XCTAssertEqual(e.image, patterned)
        XCTAssertFalse(e.dirty)
        e.insert(Bitmap(width: 8, height: 8, color: 0xffa01f01))
        let selection = try XCTUnwrap(e.selection)
        XCTAssertEqual(Set(selection.content.pixels), [0xff000000, 0xffffffff])
    }

    func testPaletteBytesAndPartialLoadKeepExistingSwatchesAndDrawing() throws {
        let expected = Data([
            82, 73, 70, 70, 24, 0, 0, 0, 80, 65, 76, 32, 100, 97, 116, 97,
            12, 0, 0, 0, 0, 3, 2, 0, 192, 12, 94, 0, 4, 223, 46, 0
        ])
        let colors: [UInt32] = [0xffc00c5e, 0xff04df2e]
        XCTAssertEqual(PaletteFile.encode(colors), expected)
        XCTAssertEqual(PaletteFile.decode(expected), colors)
        for end in 0..<expected.count { XCTAssertNil(PaletteFile.decode(expected.prefix(end))) }
        let e = Editor()
        let original = e.palette
        let file = try fixture("Test.pal")
        try expected.write(to: file)
        e.loadPalette(from: file)
        XCTAssertEqual(e.palette, colors + original.dropFirst(2))
        XCTAssertFalse(e.dirty)
        XCTAssertFalse(e.canUndo)
        e.savePalette(to: file)
        XCTAssertEqual(PaletteFile.decode(try Data(contentsOf: file)), e.palette)
        try Data([0, 1, 2]).write(to: file)
        var warnings = 0
        e.files.warn = { _ in warnings += 1 }
        e.loadPalette(from: file)
        XCTAssertEqual(warnings, 1)
        XCTAssertEqual(e.palette, colors + original.dropFirst(2))
    }

    func testPaletteChunkAlignmentAndInvalidSizes() {
        let ramp = (0...255).map { 0xff000000 | UInt32($0) * 0x010101 }
        var data = PaletteFile.encode(ramp)
        // Optional three-byte JUNK chunk followed by one padding byte.
        data.insert(contentsOf: [74, 85, 78, 75, 3, 0, 0, 0, 3, 2, 1, 0], at: 12)
        data[4] += 12
        XCTAssertEqual(PaletteFile.decode(data), ramp)
        for index in [0, 4, 8, 16, 24, 28, 32, 35] {
            var broken = data
            broken[index] = 0xff
            XCTAssertNil(PaletteFile.decode(broken))
        }
    }

    func testPrintPreviewUsesTheCurrentDrawingAndFitPaginationWithoutPrinting() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["PAINT4MAC_UI_TESTS"] == "1")
        _ = NSApplication.shared
        let e = Editor()
        e.reset(Bitmap(width: 71, height: 19))
        let operation = e.printOperation(preview: true)
        let view = try XCTUnwrap(operation.view as? NSImageView)
        XCTAssertEqual(view.image?.size, CGSize(width: 71, height: 19))
        XCTAssertEqual(operation.printInfo.horizontalPagination, .fit)
        XCTAssertEqual(operation.printInfo.verticalPagination, .fit)
        XCTAssertTrue(operation.printPanel.options.contains(.showsPreview))
    }
}

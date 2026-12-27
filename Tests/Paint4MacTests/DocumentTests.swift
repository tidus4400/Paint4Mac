import XCTest
import PaintCore
@testable import Paint4Mac

final class DocumentTests: XCTestCase {
    private var directory: URL!
    private var editor: Editor!
    private var first: URL { directory.appendingPathComponent("First drawing.bmp") }
    private var second: URL { directory.appendingPathComponent("Zażółć.bmp") }
    private let original = Bitmap(width: 3, height: 7, color: 0xff286084)
    private let next = Bitmap(width: 7, height: 3, color: 0xffe6c03d)
    private var recent = [URL]()

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        try original.bmpData().write(to: first)
        try next.bmpData().write(to: second)
        editor = Editor()
        editor.files.recordRecent = { [unowned self] in self.recent.append($0) }
        editor.files.chooseLabeledSource = { _ in XCTFail("Unexpected file picker"); return nil }
        editor.files.chooseDestination = { _, _ in XCTFail("Unexpected save panel"); return nil }
        editor.files.confirmChanges = { _ in XCTFail("Unexpected save prompt"); return .cancel }
        editor.files.confirmPalette = { XCTFail("Unexpected palette prompt"); return false }
    }

    override func tearDownWithError() throws {
        editor = nil
        try FileManager.default.removeItem(at: directory)
    }

    private func edit() {
        editor.down(PixelPoint(1, 1), right: false, option: false, clicks: 1)
        editor.up(PixelPoint(1, 1), shift: false)
        XCTAssertTrue(editor.dirty)
    }

    func testFinderOpensReplaceCleanDrawingAndResetTransientState() {
        var focused = 0
        editor.requestFocus = { focused += 1 }
        editor.openExternal(first)
        XCTAssertEqual(editor.image, original)
        editor.zoom = 4
        editor.grid = true
        edit()
        editor.undo()
        editor.selectAll()
        let previous = focused
        editor.openExternal(second)
        XCTAssertEqual(focused, previous + 1)
        XCTAssertEqual(editor.image, next)
        XCTAssertEqual(editor.title, second.lastPathComponent)
        XCTAssertFalse(editor.dirty)
        XCTAssertNil(editor.selection)
        XCTAssertTrue(editor.future.isEmpty && editor.past.isEmpty)
        XCTAssertEqual(editor.zoom, 1)
        XCTAssertFalse(editor.grid)
        XCTAssertEqual(recent, [first, second])
    }

    func testRepeatedFinderOpenDoesNotLoseEditsOrHistory() {
        editor.openExternal(first)
        edit()
        editor.selectAll()
        let drawing = editor.image
        editor.openExternal(first)
        editor.openExternal(directory.appendingPathComponent("./First drawing.bmp"))
        XCTAssertEqual(editor.image, drawing)
        XCTAssertNotNil(editor.selection)
        XCTAssertEqual(recent, [first])
        XCTAssertTrue(editor.dirty)
        editor.undo()
        XCTAssertEqual(editor.image, original)
        XCTAssertFalse(editor.dirty)
    }

    func testOpenFromFinderPreservesDialogDraftAndRejectsRemoteURLs() throws {
        editor.openExternal(first)
        editor.dialog = .text
        XCTAssertFalse(editor.mayDiscard(), "A clean canvas can still have an uncommitted text draft")
        editor.newImage()
        XCTAssertFalse(editor.open(second))
        editor.openExternal(second)
        XCTAssertEqual(editor.dialog, .text)
        editor.dialog = nil
        editor.openExternal(try XCTUnwrap(URL(string: "https://example.invalid/icon.png")))
        XCTAssertEqual(editor.image, original)
        XCTAssertEqual(recent, [first])
        XCTAssertNil(editor.warning)
    }

    func testCancelAndDiscardOnDifferentFile() {
        editor.openExternal(first)
        edit()
        let drawing = editor.image
        var prompts = [String]()
        editor.files.confirmChanges = { prompts.append($0); return .cancel }
        editor.openExternal(second)
        XCTAssertEqual(prompts, [first.lastPathComponent])
        XCTAssertEqual(editor.image, drawing)
        XCTAssertEqual(editor.url, first)
        XCTAssertEqual(editor.past, [original])
        XCTAssertEqual(recent, [first])
        editor.files.confirmChanges = { _ in .discard }
        editor.openExternal(second)
        XCTAssertEqual(editor.image, next)
        XCTAssertEqual(Bitmap(file: first), original)
        XCTAssertEqual(recent, [first, second])
        XCTAssertTrue(editor.past.isEmpty)
    }

    func testPanelOpenAndRepeatedSavesEachAcquireAndReleaseAccess() {
        var access = [String]()
        var snapshots = [Bitmap?]()
        editor.files.startAccess = { url in
            access.append("start " + url.lastPathComponent)
            return true
        }
        editor.files.stopAccess = { url in
            snapshots.append(Bitmap(file: url))
            access.append("stop " + url.lastPathComponent)
        }

        editor.receive(.success(first), for: .open)
        let pair = ["start " + first.lastPathComponent, "stop " + first.lastPathComponent]
        XCTAssertEqual(access, pair)
        edit()
        let edited = editor.image
        XCTAssertTrue(editor.save())
        XCTAssertEqual(access, pair + pair)
        editor.undo()
        XCTAssertTrue(editor.dirty)
        XCTAssertTrue(editor.save())
        XCTAssertEqual(access, pair + pair + pair)
        XCTAssertEqual(snapshots, [original, edited, original])
        XCTAssertFalse(editor.dirty)
    }

    func testFailedSaveAsReleasesDestinationAndCanRetryWithoutAScope() {
        editor.openExternal(first)
        edit()
        let missing = directory.appendingPathComponent("missing/copy.png")
        var acquired = [URL]()
        var released = [URL]()
        editor.files.startAccess = { url in
            acquired.append(url)
            return url == missing
        }
        editor.files.stopAccess = { released.append($0) }
        editor.files.chooseDestination = { _, depth in (missing, depth) }

        XCTAssertFalse(editor.save(as: true))
        XCTAssertEqual(released, [missing])
        XCTAssertEqual(editor.url, first)
        XCTAssertEqual(editor.saved, original)
        XCTAssertTrue(editor.dirty)
        editor.warning = nil
        XCTAssertTrue(editor.save())
        XCTAssertEqual(acquired, [missing, first])
        XCTAssertEqual(released, [missing])
        XCTAssertEqual(Bitmap(file: first), editor.image)
    }

    func testSaveBeforeSwitchWritesOldDrawingToItsOwnFile() {
        editor.openExternal(first)
        edit()
        let edited = editor.image
        editor.files.confirmChanges = { _ in .save }
        editor.openExternal(second)
        XCTAssertEqual(Bitmap(file: first), edited)
        XCTAssertEqual(editor.image, next)
        XCTAssertEqual(editor.url, second)
        XCTAssertFalse(editor.dirty)
        XCTAssertEqual(recent, [first, first, second])
    }

    func testCancelledOrFailedSavePreventsReplacementAndPreservesUndo() {
        editor.reset(original)
        edit()
        editor.files.confirmChanges = { name in XCTAssertEqual(name, "Untitled"); return .save }
        editor.files.chooseDestination = { _, _ in nil }
        editor.openExternal(second)
        XCTAssertTrue(editor.dirty)
        XCTAssertNil(editor.url)
        XCTAssertNil(editor.warning)
        let missing = directory.appendingPathComponent("missing/Untitled.bmp")
        editor.files.chooseDestination = { _, depth in (missing, depth) }
        editor.openExternal(second)
        XCTAssertTrue(editor.dirty)
        XCTAssertNil(editor.url)
        XCTAssertNotNil(editor.warning)
        editor.warning = nil
        XCTAssertTrue(recent.isEmpty)
        editor.undo()
        XCTAssertEqual(editor.image, original)
    }

    func testMissingOrCorruptFileCannotDiscardChanges() throws {
        editor.openExternal(first)
        edit()
        let edited = editor.image
        let bad = directory.appendingPathComponent("bad.bmp")
        editor.openExternal(bad)
        XCTAssertNotNil(editor.warning)
        XCTAssertFalse(editor.openExternal(second))
        editor.warning = nil
        try Data([0x42, 0x4d, 0, 0]).write(to: bad)
        editor.openExternal(bad)
        XCTAssertNotNil(editor.warning)
        XCTAssertEqual(editor.image, edited)
        XCTAssertEqual(editor.url, first)
        XCTAssertEqual(editor.past, [original])
        XCTAssertEqual(recent, [first])
    }

    func testCancelFilePickerAndNewKeepHistoryUntilDiscardConfirmed() {
        editor.openExternal(first)
        edit()
        editor.requestImport(.open)
        XCTAssertTrue(editor.isImporting)
        XCTAssertEqual(editor.importKind, .open)
        XCTAssertFalse(editor.openExternal(second))
        XCTAssertFalse(editor.mayDiscard())
        editor.isImporting = false // SwiftUI dismisses a canceled panel without calling completion.
        editor.files.confirmChanges = { _ in .cancel }
        editor.newImage()
        XCTAssertTrue(editor.dirty)
        XCTAssertEqual(editor.past, [original])
        editor.files.confirmChanges = { _ in .discard }
        editor.newImage()
        XCTAssertNil(editor.url)
        XCTAssertEqual(editor.image, Bitmap(width: original.width, height: original.height))
        XCTAssertFalse(editor.dirty)
        XCTAssertTrue(editor.past.isEmpty)
    }

    func testImportRoutesOpenInsertAndPaletteWithoutChangingThePasteDestination() throws {
        let palette = directory.appendingPathComponent("Colors.pal")
        try PaletteFile.encode([0xff12abcd]).write(to: palette)
        func select(_ kind: ImportKind, _ url: URL) {
            editor.files.chooseLabeledSource = { source in
                XCTAssertEqual(source, kind)
                return url
            }
            editor.requestImport(kind)
            if editor.isImporting {
                XCTAssertEqual(editor.importKind, kind)
                editor.requestImport(.open)
                XCTAssertEqual(editor.importKind, kind)
                editor.isImporting = false
                editor.receive(.success(url), for: kind)
            }
        }
        select(.open, first)
        XCTAssertEqual(editor.url, first)
        XCTAssertEqual(editor.image, original)
        select(.palette, palette)
        XCTAssertEqual(editor.palette.first, 0xff12abcd)
        XCTAssertFalse(editor.dirty)
        select(.paste, second)
        XCTAssertFalse(editor.canPresent)
        XCTAssertFalse(editor.openExternal(second))
        XCTAssertEqual(editor.image, original)
        editor.resolvePaste(.enlarge)
        XCTAssertEqual(editor.selection?.content, next)
        XCTAssertEqual(editor.url, first)
        XCTAssertEqual(recent, [first])
        editor.undo()
        XCTAssertEqual(editor.image, original)
        XCTAssertFalse(editor.dirty)
    }

    func testFilePanelFiltersAndFailurePreserveEditsAndActiveDrafts() {
        XCTAssertEqual(ImportKind.open.types.compactMap(\.preferredFilenameExtension), ["bmp", "png", "pcx"])
        XCTAssertEqual(ImportKind.paste.types, ImportKind.open.types)
        XCTAssertEqual(ImportKind.paste.prompt, "Insert")
        XCTAssertEqual(ImportKind.palette.types.first?.preferredFilenameExtension, "pal")
        XCTAssertNotNil(ImportKind.palette.message)
        editor.openExternal(first)
        edit()
        let edited = editor.image
        editor.receive(.failure(CocoaError(.fileReadNoPermission)), for: .open)
        XCTAssertNotNil(editor.warning)
        XCTAssertFalse(editor.mayDiscard())
        editor.warning = nil
        editor.isExportingPalette = true
        XCTAssertFalse(editor.openExternal(second))
        XCTAssertFalse(editor.mayDiscard())
        editor.isExportingPalette = false
        editor.dialog = .text
        editor.requestImport(.open)
        XCTAssertFalse(editor.isImporting)
        editor.receive(.success(second), for: .paste)
        XCTAssertEqual(editor.dialog, .text)
        XCTAssertEqual(editor.image, edited)
        XCTAssertEqual(editor.past, [original])
    }

    func testCopyToFlattensMaskedPixelsWithoutChangingDocumentOrSavePoint() throws {
        editor.openExternal(first)
        XCTAssertFalse(editor.save(selectionOnly: true))
        edit()
        let edited = editor.image
        var mask = next
        mask[0, 0] = 0
        editor.selection = Selection(content: mask, origin: PixelPoint(1, 1), underlay: original)
        let output = directory.appendingPathComponent("Selection.png")
        editor.files.chooseDestination = { name, depth in
            XCTAssertEqual(name, "Selection.bmp")
            return (output, depth)
        }
        XCTAssertTrue(editor.save(as: true, selectionOnly: true))
        mask[0, 0] = editor.background
        XCTAssertEqual(try XCTUnwrap(Bitmap(file: output)), mask)
        XCTAssertEqual(editor.url, first)
        XCTAssertEqual(editor.image, edited)
        XCTAssertTrue(editor.dirty)
        XCTAssertEqual(editor.saved, original)
        XCTAssertEqual(recent, [first])
    }

    func testSaveAsHonorsPaletteConfirmationAndDepthAndRejectsOtherExtensions() throws {
        editor.reset(original)
        edit()
        let unsupported = directory.appendingPathComponent("file.jpg")
        editor.files.chooseDestination = { _, d in (unsupported, d) }
        XCTAssertFalse(editor.save())
        XCTAssertFalse(FileManager.default.fileExists(atPath: unsupported.path))
        XCTAssertNotNil(editor.warning)
        editor.warning = nil
        for depth in [BMPDepth.monochrome, .sixteen, .indexed] {
            let url = directory.appendingPathComponent("export-\(depth.rawValue).BMP")
            editor.files.chooseDestination = { _, _ in (url, depth) }
            editor.files.confirmPalette = { false }
            XCTAssertFalse(editor.save(as: true))
            XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
            editor.files.confirmPalette = { true }
            XCTAssertTrue(editor.save(as: true))
            XCTAssertEqual(try Data(contentsOf: url)[28], UInt8(depth.rawValue))
            XCTAssertEqual(editor.url, url)
            XCTAssertEqual(editor.depth, depth)
            XCTAssertFalse(editor.dirty)
        }
        XCTAssertEqual(recent.count, 3)
    }
}

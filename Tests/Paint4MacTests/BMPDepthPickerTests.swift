import SwiftUI
import XCTest
import PaintCore
@testable import Paint4Mac

final class BMPDepthPickerTests: XCTestCase {
    @MainActor func testPickerStartsAtDocumentDepthAndCancelKeepsIt() async {
        let editor = Editor()
        for depth in BMPDepth.allCases {
            editor.reset(Bitmap(width: 3, height: 2), depth: depth)
            editor.files.chooseDestination = { _, initial in
                let selection = BMPDepthSelection(initial)
                let picker = BMPDepthPicker(selection: selection)
                XCTAssertEqual(picker.$selection.depth.wrappedValue, depth)
                let changed: BMPDepth = depth == .indexed ? .sixteen : .indexed
                picker.$selection.depth.wrappedValue = changed
                XCTAssertEqual(selection.depth, changed)
                return nil
            }
            XCTAssertFalse(editor.save(as: true))
            XCTAssertEqual(editor.depth, depth)
            XCTAssertNil(editor.url)
            XCTAssertFalse(editor.dirty)
        }
    }

    @MainActor func testAcceptedPickerChoiceSetsSavedBitmapDepth() async throws {
        let file = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString).appendingPathExtension("bmp")
        defer { try? FileManager.default.removeItem(at: file) }
        let editor = Editor()
        editor.reset(Bitmap(width: 3, height: 2))
        editor.files.recordRecent = { _ in }
        editor.files.confirmPalette = { true }
        for depth in BMPDepth.allCases {
            editor.files.chooseDestination = { _, initial in
                let selection = BMPDepthSelection(initial)
                let picker = BMPDepthPicker(selection: selection)
                picker.$selection.depth.wrappedValue = depth
                return (file, selection.depth)
            }
            XCTAssertTrue(editor.save(as: true))
            XCTAssertEqual(editor.depth, depth)
            XCTAssertEqual(try Data(contentsOf: file)[28], UInt8(depth.rawValue))
        }
    }
}

import PaintCore
import XCTest

/// Describe the visible ink as "row:first-last,single" in canvas coordinates.
/// Comparing every row catches both gaps and extra pixels, including stray previews.
func assertInk(_ image: Bitmap, _ rows: String, file: StaticString = #filePath, line: UInt = #line) {
    var actual: [String] = []
    for y in 0..<image.height {
        var runs: [String] = []
        var x = 0
        while x < image.width {
            if image[x, y] == 0xffffffff {
                x += 1
                continue
            }
            guard image[x, y] == 0xff000000 else {
                return XCTFail("Unexpected color at (\(x), \(y))", file: file, line: line)
            }
            let first = x
            repeat { x += 1 } while x < image.width && image[x, y] == 0xff000000
            runs.append(x == first + 1 ? "\(first)" : "\(first)-\(x - 1)")
        }
        if !runs.isEmpty { actual.append("\(y):" + runs.joined(separator: ",")) }
    }
    XCTAssertEqual(actual, rows.split(whereSeparator: \.isWhitespace).map(String.init), file: file, line: line)
}

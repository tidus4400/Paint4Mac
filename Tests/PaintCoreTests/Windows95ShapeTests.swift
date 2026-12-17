import PaintCore
import XCTest

/// Pixel runs recorded after individual drags on a white Windows 95 Paint canvas at 1×.
final class Windows95ShapeTests: XCTestCase {
    private let blank = Bitmap(width: 50, height: 45)
    private let ink: UInt32 = 0xff000000
    private let start = PixelPoint(5, 5)

    func testPolygonOpenSegmentsAndClosingEdge() {
        let corners = [start, PixelPoint(25, 11), PixelPoint(10, 18)]
        var image = blank
        image.polygon(Array(corners.prefix(2)), color: ink, closed: false)
        assertInk(image, "5:5-6 6:7-10 7:11-13 8:14-16 9:17-20 10:21-23 11:24")

        image = blank
        image.polygon(corners, color: ink, closed: false)
        assertInk(image, """
            5:5-6 6:7-10 7:11-13 8:14-16 9:17-20 10:21-23 11:24-25
            12:22-23 13:20-21 14:18-19 15:16-17 16:14-15 17:12-13 18:11
            """)

        image = blank
        image.polygon(corners, color: ink)
        assertInk(image, """
            5:5-6 6:5,7-10 7:6,11-13 8:6,14-16 9:7,17-20 10:7,21-23 11:7,24-25
            12:8,22-23 13:8,20-21 14:8,18-19 15:9,16-17 16:9,14-15 17:10,12-13 18:10-11
            """)
    }

    func testFilledPolygonInteriorAndSolidFootprint() {
        let corners = [start, PixelPoint(25, 11), PixelPoint(10, 18)]
        var image = blank
        // Right button with red paper and black ink. Isolate the interior.
        image.polygon(corners, color: 0xffff0000, fill: ink)
        image.pixels = image.pixels.map { $0 == 0xffff0000 ? 0xffffffff : $0 }
        assertInk(image, """
            6:6 7:7-10 8:7-13 9:8-16 10:8-20 11:8-23 12:9-21
            13:9-19 14:9-17 15:10-15 16:10-13 17:11
            """)

        image = blank
        image.polygon(corners, color: ink, fill: ink, solid: true)
        assertInk(image, """
            4:4-5 5:4-9 6:4-13 7:4-16 8:5-19 9:5-23 10:6-25 11:6-25
            12:6-25 13:7-22 14:7-20 15:7-18 16:8-16 17:8-14 18:9-12
            """)
    }
}

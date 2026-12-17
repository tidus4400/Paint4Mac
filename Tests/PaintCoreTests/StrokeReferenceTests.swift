import PaintCore
import XCTest

/// Each row lists the runs observed in Windows 95 Paint at 1× after releasing
/// the mouse. Compare the entire drawing, including untouched paper.
final class StrokeReferenceTests: XCTestCase {
    private let ink: UInt32 = 0xff000000

    func testAirbrushTapDensityAndFullReach() {
        // A fixed stream exercises repeats and the rim, without assuming
        // Windows and macOS choose identical random coordinates.
        struct Stream: RandomNumberGenerator {
            var state: UInt64 = 95
            mutating func next() -> UInt64 {
                state = state &* 6364136223846793005 &+ 1442695040888963407
                return state
            }
        }
        var stream = Stream()
        let blank = Bitmap(width: 27, height: 27)
        for radius in [4, 8, 12] {
            var counts: Set<Int> = [], farthest = 0
            for _ in 0..<256 {
                var image = blank
                image.spray(at: .init(13, 13), color: ink, radius: radius, using: &stream)
                let dots = image.pixels.indices.filter { image.pixels[$0] == ink }
                counts.insert(dots.count)
                for i in dots {
                    let x = i % image.width - 13, y = i / image.width - 13
                    farthest = max(farthest, x * x + y * y)
                }
            }
            XCTAssertEqual(counts.max(), 10)
            XCTAssertTrue(counts.contains(9))
            XCTAssertEqual(farthest, radius * radius)
        }
    }

    func testBrushPresetStamps() {
        var image = Bitmap(width: 110, height: 110)
        func dab(_ x: Int, _ y: Int, _ size: Int, _ tip: BrushTip) {
            let p = PixelPoint(x, y)
            image.line(p, p, color: ink, size: size, tip: tip)
        }
        dab(10, 10, 4, .round)
        for (x, size) in [(40, 8), (70, 5), (100, 2)] {
            dab(x, 10, size - 1, .round)
            dab(x, 40, size, .square)
            dab(x, 70, size, .slash)
            dab(x, 100, size, .backslash)
        }
        assertInk(image, """
            7:39-41 8:9-10,38-42,69-70 9:8-11,37-43,68-71 10:8-11,37-43,68-71,100
            11:9-10,37-43,69-70 12:38-42 13:39-41
            36:36-43 37:36-43 38:36-43,68-72 39:36-43,68-72,99-100 40:36-43,68-72,99-100
            41:36-43,68-72 42:36-43,68-72 43:36-43
            66:43 67:42 68:41,72 69:40,71,100 70:39,70,99 71:38,69 72:37,68 73:36
            96:36 97:37 98:38,68 99:39,69,99 100:40,70,100 101:41,71 102:42,72 103:43
            """)
    }

    func testBrushSweepsInBothDirections() {
        var image = Bitmap(width: 200, height: 60)
        for (i, tip) in [BrushTip.round, .square, .slash, .backslash].enumerated() {
            let x = 10 + 50 * i, size = tip == .round ? 7 : 8
            image.line(.init(x, 10), .init(x + 20, 20), color: ink, size: size, tip: tip)
            image.line(.init(x, 45), .init(x + 20, 35), color: ink, size: size, tip: tip)
        }
        assertInk(image, """
            6:56-63,113,156 7:9-11,56-65,112-115,157-158 8:8-13,56-67,111-117,158-160
            9:7-15,56-69,110-119,159-162 10:7-17,56-71,109-121,160-164 11:7-19,56-73,108-123,161-166
            12:8-21,56-75,107-125,162-168 13:9-23,56-77,106-127,163-170 14:9-25,56-79,105-129,164-172
            15:11-27,58-81,107-131,166-174 16:13-29,60-83,109-133,168-176 17:15-31,62-83,111-132,170-177
            18:17-32,64-83,113-131,172-178 19:19-33,66-83,115-130,174-179 20:21-33,68-83,117-129,176-180
            21:23-33,70-83,119-128,178-181 22:25-32,72-83,121-127,180-182 23:27-31,74-83,123-126,182-183
            31:76-83,133,176 32:29-31,74-83,131-132,174-177 33:27-32,72-83,129-131,172-178
            34:25-33,70-83,127-130,170-179 35:23-33,68-83,125-129,168-180 36:21-33,66-83,123-128,166-181
            37:19-32,64-83,121-127,164-182 38:17-31,62-83,119-126,162-183 39:15-31,60-83,117-125,160-184
            40:13-29,58-81,115-123,158-182 41:11-27,56-79,113-121,156-180 42:9-25,56-77,112-119,157-178
            43:8-23,56-75,111-117,158-176 44:7-21,56-73,110-115,159-174 45:7-19,56-71,109-113,160-172
            46:7-17,56-69,108-111,161-170 47:8-15,56-67,107-109,162-168 48:9-13,56-65,106-107,163-166
            """)
    }

    func testEraserPresetStampsAndSweeps() {
        var image = Bitmap(width: 200, height: 80, color: ink)
        let white: UInt32 = 0xffffffff
        image.line(.init(18, 20), .init(18, 20), color: white, size: 8, tip: .square)
        for (i, size) in [4, 6, 8, 10].enumerated() {
            let x = 50 + 40 * i
            image.line(.init(x, 20), .init(x, 20), color: white, size: size, tip: .square)
            image.line(.init(x - 10, 50), .init(x + 10, 60), color: white, size: size, tip: .square)
        }
        // The reference drawing was black. Compare the erased white runs.
        image.invert()
        assertInk(image, """
            15:165-174 16:14-21,126-133,165-174 17:14-21,87-92,126-133,165-174
            18:14-21,48-51,87-92,126-133,165-174 19:14-21,48-51,87-92,126-133,165-174
            20:14-21,48-51,87-92,126-133,165-174 21:14-21,48-51,87-92,126-133,165-174
            22:14-21,87-92,126-133,165-174 23:14-21,126-133,165-174 24:165-174
            45:155-164 46:116-123,155-166 47:77-82,116-125,155-168 48:38-41,77-84,116-127,155-170
            49:38-43,77-86,116-129,155-172 50:38-45,77-88,116-131,155-174 51:38-47,77-90,116-133,155-176
            52:38-49,77-92,116-135,155-178 53:40-51,77-94,116-137,155-180 54:42-53,79-96,116-139,155-182
            55:44-55,81-98,118-141,155-184 56:46-57,83-100,120-143,157-184 57:48-59,85-102,122-143,159-184
            58:50-61,87-102,124-143,161-184 59:52-61,89-102,126-143,163-184 60:54-61,91-102,128-143,165-184
            61:56-61,93-102,130-143,167-184 62:95-102,132-143,169-184 63:134-143,171-184 64:173-184
            """)
    }
}

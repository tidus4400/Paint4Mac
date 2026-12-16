# Paint4Mac

A native SwiftUI bitmap editor for Intel and Apple Silicon Macs. Paint4Mac is an independent, white-room implementation inspired by the behavior of Paint in Windows 95. This first version covers the main drawing tools and bitmap workflow. It does not yet match every feature or pixel.

## Download

Paint4Mac requires macOS 11 or later. Open **Apple menu → About This Mac** and choose the row that matches your Mac.

| About This Mac shows | Version | Disk image | ZIP archive |
| --- | --- | --- | --- |
| **Chip** with an Apple name, such as Apple M1 | Apple Silicon | [Download DMG](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-AppleSilicon.dmg) | [Download ZIP](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-AppleSilicon.zip) |
| **Processor** with an Intel name, such as Intel Core i5 | Intel | [Download DMG](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-Intel.dmg) | [Download ZIP](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-Intel.zip) |

Download one file. Open the DMG and drag Paint4Mac into Applications, or unzip the ZIP and move the app there. Published builds use Apple Developer ID signing. Apple has not notarized the app, so macOS may block the first launch.

[SHA-256 checksums](https://github.com/tidus4400/Paint4Mac/releases/latest/download/SHA256SUMS.txt) · [All releases](https://github.com/tidus4400/Paint4Mac/releases) · [Changelog](CHANGELOG.md)

Starting with v0.1.1, each download supports one processor family. [Version 0.1.0](https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.0) remains available as a universal app.

## Build from source

Use a Mac with Xcode and its command-line tools. No third-party dependencies are required. Run `Scripts/build.sh` to build both apps, or choose one target.

| Build command | Output | Architecture |
| --- | --- | --- |
| `Scripts/build.sh Intel` | `build/Intel/Paint4Mac.app` | `x86_64` |
| `Scripts/build.sh AppleSilicon` | `build/AppleSilicon/Paint4Mac.app` | `arm64` |

Each app includes the matching Swift compatibility runtime for Big Sur. Local builds and development artifacts use ad hoc signatures. The [release workflow](Documentation/Releasing.md) signs published downloads separately.

To run the unit tests on a development Mac or a CI runner, use `swift test`. For [isolated manual testing](Documentation/Testing.md), transfer the app that matches the guest using a read-only disk image.

## Draw

- Choose from 16 tools. Click a swatch for the foreground, right-click for the background, or double-click to edit it. Right-drag to draw in the background color. Right-drag the eraser to replace only foreground pixels.
- Hold Shift to constrain a straight line, rectangle or ellipse. Double-click to finish a polygon. Draw the endpoints of a curve, then drag twice to bend it.
- Select an area and drag to move it. Hold Option while dragging to copy. Use the Image menu to flip, rotate, stretch, skew or invert the selection or the whole drawing. Press Escape to cancel an unfinished gesture.
- Use ⌘Z and ⇧⌘Z for three levels of undo and redo. Choose a zoom level from 100% to 800%. The pixel grid is available from 400%.
- Use ⌘S to save a BMP or PNG. BMP export supports monochrome, 16 colors, 256 colors and 24-bit color. The default is 24-bit to preserve RGB colors. PNG import flattens transparency onto white.

## Design and scope

SwiftUI owns the workspace, tools, palette, menu commands and editing sheets. A small AppKit canvas handles precise pointer input, scrolling and pixel rendering. Native Mac services handle files, fonts, clipboard and printing. The independent Swift drawing engine and BMP writer live in `Sources/PaintCore`.

The [reference notes](Documentation/Behavior.md) describe observed Windows behavior. Outstanding differences include PCX import, palette file exchange, persistent patterned monochrome drawing, physical measurement units, the dedicated bitmap view and wallpaper commands. Mac print controls and text insertion differ from the original dialogs. Images are limited to 32,768 pixels per side and 33,554,432 pixels total.

Read [the clean-room process](CONTRIBUTING.md) before contributing. No Microsoft code, artwork or installation media is included.

## License

[MIT](LICENSE). Paint4Mac is independent of Microsoft.

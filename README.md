# Paint4Mac

A native SwiftUI bitmap editor for Intel and Apple Silicon Macs. Paint4Mac is an independent, white-room implementation inspired by the behavior of Paint in Windows 95. This first version covers the main drawing tools and bitmap workflow. It does not yet match every feature or pixel.

## Download

[Download Paint4Mac.dmg](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac.dmg) · [ZIP](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac.zip) · [All versions and checksums](https://github.com/tidus4400/Paint4Mac/releases) · [Changelog](CHANGELOG.md)

Each download includes a universal app for Intel and Apple Silicon Macs running macOS 11 or later. Open the DMG and drag Paint4Mac into Applications, or unzip the ZIP and move the app there. Published builds use Apple Developer ID signing. The app has not been notarized by Apple, so macOS may block the first launch.

## Build a universal app

Use a Mac with Xcode and its command-line tools. No third-party dependencies are required.

```sh
Scripts/build.sh
```

The script compiles both architectures for macOS 11 or later, includes the Swift compatibility runtime for Big Sur, and checks the local signature. The result is `build/Paint4Mac.app`. Local builds and development artifacts use ad hoc signatures. The [release workflow](Documentation/Releasing.md) signs published downloads separately.

To run the unit tests on a development Mac or a CI runner, use `swift test`. For isolated manual testing, copy the complete app into a guest using a read-only disk image. See [verification](Documentation/Testing.md).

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

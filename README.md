# Paint4Mac

[![Mac builds and releases](https://github.com/tidus4400/Paint4Mac/actions/workflows/checks.yml/badge.svg?branch=main)](https://github.com/tidus4400/Paint4Mac/actions/workflows/checks.yml)
[![Latest release](https://img.shields.io/github/v/release/tidus4400/Paint4Mac)](https://github.com/tidus4400/Paint4Mac/releases/latest)
[![Total downloads](https://img.shields.io/github/downloads/tidus4400/Paint4Mac/total)](https://github.com/tidus4400/Paint4Mac/releases)
[![macOS 11 or later](https://img.shields.io/badge/macOS-11%2B-444444?logo=apple)](#download)
[![Intel and Apple Silicon](https://img.shields.io/badge/Mac-Intel%20%7C%20Apple%20Silicon-2764aa)](#download)
[![MIT license](https://img.shields.io/github/license/tidus4400/Paint4Mac)](LICENSE)

A native SwiftUI bitmap editor for Intel and Apple Silicon Macs. Paint4Mac is an independent, white-room implementation inspired by the behavior of Paint in Windows 95. It includes 16 drawing tools, three levels of undo, and BMP, PNG and PCX support.

## Download

Paint4Mac requires macOS 11 or later. Open **Apple menu → About This Mac** and choose the row that matches your Mac.

| About This Mac shows | Version | Disk image | ZIP archive |
| --- | --- | --- | --- |
| **Chip** with an Apple name, such as Apple M1 | Apple Silicon | [Download DMG](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-AppleSilicon.dmg) | [Download ZIP](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-AppleSilicon.zip) |
| **Processor** with an Intel name, such as Intel Core i5 | Intel | [Download DMG](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-Intel.dmg) | [Download ZIP](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-Intel.zip) |

Download one file. Open the DMG and drag Paint4Mac into Applications, or unzip the ZIP and move the app there. Published builds use Apple Developer ID signing. Apple has not notarized the app, so macOS may block the first launch.

[SHA-256 checksums](https://github.com/tidus4400/Paint4Mac/releases/latest/download/SHA256SUMS.txt) · [All releases](https://github.com/tidus4400/Paint4Mac/releases) · [Changelog](CHANGELOG.md)

Starting with v0.1.1, each download supports one processor family. [Version 0.1.0](https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.0) remains available as a universal app.

## Install with Homebrew

Install from the [Paint4Mac tap](https://github.com/tidus4400/homebrew-tap) on a Mac with Homebrew. It selects the correct disk image for your processor and checks its SHA-256 digest.

```sh
brew install --cask tidus4400/tap/paint4mac
```

The tap tracks stable releases. To upgrade an existing Homebrew installation, run

```sh
brew update
brew upgrade --cask paint4mac
```

## Build from source

Use a Mac with Xcode and its command-line tools. No third-party dependencies are required. Run `Scripts/build.sh` to build both apps, or choose one target.

| Build command | Output | Architecture |
| --- | --- | --- |
| `Scripts/build.sh Intel` | `build/Intel/Paint4Mac.app` | `x86_64` |
| `Scripts/build.sh AppleSilicon` | `build/AppleSilicon/Paint4Mac.app` | `arm64` |

Each app includes the matching Swift compatibility runtime for Big Sur. Local builds and development artifacts use ad hoc signatures. The [release workflow](Documentation/Releasing.md) signs published downloads separately.

Use `swift test` for the drawing and editor tests. [The full suite](Documentation/Testing.md) also checks SwiftUI views, native events and the packaged app in a graphical macOS session. Branch pushes and pull requests run the regular tests on both Mac architectures. Only release tags trigger [CodeQL scans](Documentation/Releasing.md#codeql-on-release-tags) for GitHub Actions, Python and Swift. Both builds and all three scans must pass on the tagged commit before signing. GitHub verifies the signed packages before publication.

## Draw

- Choose from 16 tools. Click a swatch for the foreground, right-click for the background, or double-click to edit it. Right-drag to draw in the background color. Right-drag the eraser to replace only foreground pixels.
- Hold Shift to constrain a straight line, rectangle or ellipse. Double-click to finish a polygon. Draw the endpoints of a curve, then drag twice to bend it.
- Select an area and drag to move it. Hold Option while dragging to copy. Use the Image menu to flip, rotate, stretch, skew or invert the selection or the whole drawing. Press Escape to cancel an unfinished gesture.
- Use ⌘Z and ⇧⌘Z for three levels of undo and redo. Press ⌘0 to return to actual size.
- Point at the canvas and hold ⌘ while rolling the mouse wheel up to zoom in or down to zoom out. On a trackpad, spread two fingers to zoom in or pinch to zoom out. Zoom ranges from 100% to 800%, with a pixel grid available from 400%.
- Open BMP, PNG or PCX in the same window from Finder. Opening the current file again keeps edits. PCX imports prompt for a new BMP or PNG on Save.
- Use ⌘S to save a BMP or PNG. BMP export supports monochrome, 16 colors, 256 colors and 24-bit color. The default is 24-bit to preserve RGB colors. PNG import flattens transparency onto white.
- Press ⌘E for canvas size and black-and-white mode. Physical dimensions use 96 pixels per inch. The Colors menu loads the first 28 swatches of a Windows RIFF palette and saves the displayed swatches to a .pal file.
- Press ⌘F to view the bitmap alone. Click or press Escape to return. Choose File → Print Preview to check the page before printing.

## Design and scope

SwiftUI owns the workspace, tools, palette and editing sheets. AppKit hosts them in one window, routes file opens, validates menus and handles precise pointer input, scrolling and pixel rendering. Native Mac services handle files, fonts, clipboard and printing. The independent Swift drawing engine and BMP writer live in `Sources/PaintCore`.

The [reference notes](Documentation/Behavior.md) describe observed Windows behavior. The print preview uses the macOS print panel, and text insertion uses a SwiftUI sheet. Rendering, fonts and pixel patterns can differ from Windows 95. Images are limited to 32,768 pixels per side and 33,554,432 pixels total.

Read [the clean-room process](CONTRIBUTING.md) before contributing. No Microsoft code, artwork or installation media is included.

## License

[MIT](LICENSE). Paint4Mac is independent of Microsoft.

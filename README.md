# Paint4Mac

<img src="Resources/Paint4Mac.svg" align="right" width="88" height="88" alt="Paint4Mac app icon">

Paint4Mac is a native Mac bitmap editor inspired by Paint in Windows 95. Draw pixel art, touch up images and add text with 16 tools. Open and save BMP and PNG files, or import a PCX image.

[![Mac builds and releases](https://github.com/tidus4400/Paint4Mac/actions/workflows/checks.yml/badge.svg?branch=main)](https://github.com/tidus4400/Paint4Mac/actions/workflows/checks.yml)
[![Latest release](https://img.shields.io/github/v/release/tidus4400/Paint4Mac)](https://github.com/tidus4400/Paint4Mac/releases/latest)
[![Total downloads](https://img.shields.io/github/downloads/tidus4400/Paint4Mac/total)](https://github.com/tidus4400/Paint4Mac/releases)
[![macOS 11 or later](https://img.shields.io/badge/macOS-11%2B-444444?logo=apple)](#download)
[![Intel and Apple Silicon](https://img.shields.io/badge/Mac-Intel%20%7C%20Apple%20Silicon-2764aa)](#download)
[![MIT license](https://img.shields.io/github/license/tidus4400/Paint4Mac)](LICENSE)

[Installation](#installation) · [Legacy Mode](#legacy-mode) · [Features](#features) · [Quick start](#quick-start) · [User guide](Documentation/UserGuide.md) · [Build from source](#build-from-source) · [Changelog](CHANGELOG.md)

![Paint4Mac in Legacy Mode with the Brush selected and a pixel-art sunset over Echo Lake on the canvas](Documentation/Screenshots/legacy-workspace.png)

*Paint4Mac starts in the Mac layout. Choose **View → Legacy Mode** for the workspace shown above.*

## Installation

Paint4Mac runs on **macOS 11 Big Sur or later**. Choose a [direct download](#download) or [install with Homebrew](#homebrew). Both methods install the latest stable release.

### Download

Open **Apple menu → About This Mac**, look for **Chip** or **Processor** and download **one** file from the matching row. The DMG and ZIP contain the same app.

| About This Mac shows | Mac version | Disk image | ZIP archive |
| --- | --- | --- | --- |
| **Chip** with an Apple name, such as M1 | Apple Silicon | [Apple Silicon DMG](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-AppleSilicon.dmg) | [Apple Silicon ZIP](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-AppleSilicon.zip) |
| **Processor** with an Intel name, such as Core i5 | Intel | [Intel DMG](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-Intel.dmg) | [Intel ZIP](https://github.com/tidus4400/Paint4Mac/releases/latest/download/Paint4Mac-Intel.zip) |

- **DMG** — Open the disk image, drag **Paint4Mac** to **Applications**, then eject the disk image.
- **ZIP** — Double-click the archive and move **Paint4Mac** to **Applications**.

Open **Paint4Mac** from **Applications**. To update later, quit the app and replace it with a fresh download for the same Mac.

[Latest release notes](https://github.com/tidus4400/Paint4Mac/releases/latest) · [SHA-256 checksums](https://github.com/tidus4400/Paint4Mac/releases/latest/download/SHA256SUMS.txt) · [All releases](https://github.com/tidus4400/Paint4Mac/releases)

### Homebrew

If you use Homebrew, install from the [Paint4Mac tap](https://github.com/tidus4400/homebrew-tap). Homebrew selects the correct build for your Mac.

```sh
brew install --cask tidus4400/tap/paint4mac
```

Open **Paint4Mac** from **Applications**. To update a Homebrew installation, quit Paint4Mac and run

```sh
brew update
brew upgrade --cask paint4mac
```

### First launch

Starting with v0.1.8, releases require a Developer ID signature and Apple notarization. Both the ZIP and the disk image contain the same app with Apple’s ticket attached, so macOS can check it offline. [Earlier releases](https://github.com/tidus4400/Paint4Mac/releases) may lack a ticket. If macOS blocks the app, verify the download source and follow [Apple’s guidance for opening downloaded apps](https://support.apple.com/en-us/102445).

## Legacy Mode

Select a tool on the left and pick its settings just below the toolbox. Click a swatch in the two-row color box to set the foreground, or right-click to set the background. Drag a blue handle on the right or bottom edge of the canvas to resize the drawing.

Move the pointer over the drawing to preview the [active tool](Documentation/UserGuide.md#legacy-mode). Brush shows the tip in your chosen color. Eraser shows the square it will cover. Both previews follow the pixel grid as you zoom. At 100%, Magnifier outlines the area that will fill the window.

![Editing the Echo Lake caption in Legacy Mode with the floating Fonts toolbar and eight resize handles](Documentation/Screenshots/legacy-text.png)

Choose **Text** and drag a box to add a caption. Use **View → Text Toolbar** to show the floating **Fonts** window in Legacy Mode. In either layout, drag the box border to move the caption or a handle to change its width. The words wrap as you resize. Press **⌘Return** to insert the caption into the bitmap.

Choose **View → Legacy Mode** again between edits to return to the Mac layout. Your drawing, selection, zoom and undo history stay in place. Paint4Mac remembers your layout next time you open it.

[More about Legacy Mode](Documentation/UserGuide.md#legacy-mode) · [Moving and resizing text](Documentation/UserGuide.md#moving-and-resizing-text)

## Features

| Task | What you can do |
| --- | --- |
| [Switch layouts](Documentation/UserGuide.md#legacy-mode) | Choose **View → Legacy Mode** for a Windows 95-style workspace with compact tools, in-window menus and a two-row color box. Switch back at any time between edits. |
| [Draw and paint](Documentation/UserGuide.md#drawing-tools) | Use a one-pixel pencil, four brush tips, an airbrush, an eraser, fills, lines, two-bend curves, shapes and text boxes. |
| [Work with color](Documentation/UserGuide.md#colors-and-palettes) | Pick colors from the canvas, edit 28 swatches, exchange Windows palettes and draw in black and white. |
| [Edit a selection](Documentation/UserGuide.md#selections-and-pasting) | Choose **Select** for a rectangle or **Free selection** to trace a shape. Drag a handle to resize, Shift-drag to stamp copies or right-click for editing commands. Undo or redo up to three edits. |
| [Resize and transform](Documentation/UserGuide.md#canvas-size-and-transforms) | Crop or extend the canvas. Flip, rotate, stretch, skew or invert the selection or the full image. |
| [Inspect pixels](Documentation/UserGuide.md#zoom-and-navigation) | Zoom from 100% to 800%, show a thumbnail above 100% and turn on the pixel grid at 400% or higher. |
| [Save and print](Documentation/UserGuide.md#files-and-printing) | Save PNG or BMP, convert PCX to either format, choose a BMP color depth and preview a print. |

## Quick start

1. Launch Paint4Mac. Start on the blank white canvas or press **⌘O** to open an image.
2. Choose **Brush** in the left toolbox. Pick a tip and size in the top bar or below the toolbox in Legacy Mode. Click a color at the bottom, then drag on the canvas.
3. Choose **Text**, drag a box and type a caption. Drag the border to move it or a handle to resize the box. Zoom in to check the lettering pixel by pixel. Press **⌘Return** to insert it as shown and **⌘Z** to undo.
4. Choose **File → Save As…** (⇧⌘S). Name the file `drawing.png` or `drawing.bmp`. The extension selects the format. Press **⌘S** to save later edits to that file. If you opened an existing BMP or PNG, **⌘S** updates the original until you choose **Save As…**.

With **Curve**, click the start and end pixels separately or drag between them. Then click or drag twice to bend the line.

Hold **Shift** to lock a Pencil stroke or constrain a line or shape. To cancel a stroke before releasing, press the other mouse button or Escape. With **Pick color**, drag to preview and release on the color you want.

**Opening a transparent PNG?** Paint4Mac places the image on a white background. Use **Save As…** with a new filename to preserve the original transparency.

To [zoom around the pointer](Documentation/UserGuide.md#mouse-and-trackpad), hold **⌘** and roll the mouse wheel up or down. On a trackpad, spread two fingers to zoom in or pinch to zoom out. Press **⌘=** to zoom in, **⌘−** to zoom out and **⌘0** for actual size.

[All 16 tools](Documentation/UserGuide.md#drawing-tools) · [Keyboard shortcuts](Documentation/UserGuide.md#keyboard-shortcuts) · [File formats and printing](Documentation/UserGuide.md#files-and-printing)

## Build from source

With Xcode selected on your Mac, run the following commands to build both apps from the main branch.

```sh
git clone https://github.com/tidus4400/Paint4Mac.git
cd Paint4Mac
Scripts/build.sh
```

| Build just one version | Local app | Architecture |
| --- | --- | --- |
| `Scripts/build.sh AppleSilicon` | `build/AppleSilicon/Paint4Mac.app` | `arm64` |
| `Scripts/build.sh Intel` | `build/Intel/Paint4Mac.app` | `x86_64` |

If you already have a checkout, run `Scripts/build.sh` from its root to build your current branch. Local builds use ad hoc signatures. The [tool comparison tests](Documentation/Testing.md#windows-95-tool-comparisons) replay measured Windows 95 drawing gestures. See [development instructions](CONTRIBUTING.md#development), [testing on both Macs](Documentation/Testing.md) and [release signing](Documentation/Releasing.md).

## About Paint4Mac

Paint4Mac is an independent, [MIT-licensed](LICENSE) project built with SwiftUI and AppKit. It follows a [clean-room process](CONTRIBUTING.md#clean-room-development) based on [observations of Windows 95 Paint](Documentation/Behavior.md). The 16 Legacy Mode tool icons are original Paint4Mac drawings on a 16 × 16 grid. The project has no affiliation with Microsoft.

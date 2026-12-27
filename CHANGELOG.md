# Paint4Mac changelog

## Unreleased

## [0.1.11] - 2026-12-27

### Fixed

- In sandboxed builds, pressing ⌘S after opening a BMP or PNG with **File → Open** could show a permission error. You can now save edits back to the original file.

## [0.1.10] - 2026-12-19

### Changed

- Legacy Mode has new pointers for all 16 tools. Brush and Eraser preview the pixels they cover at each zoom level. Magnifier outlines the next view at 100%, and selection handles show the resize direction.

## [0.1.9] - 2026-12-19

### Added

- Choose **View → Legacy Mode** for a Windows 95-style workspace. Tool settings sit below the toolbox, the color box has two rows of compact swatches, and the canvas has draggable resize handles. Switching layouts keeps the drawing, selection, zoom and undo history.
- Legacy Mode has 16 original pixel icons, raised buttons and a checkered background for the selected tool. The icons and matching tool cursors stay sharp on Retina displays.
- Move an editable text box by dragging its border in either layout. Hover over any of the eight handles to see the resize direction. Text wraps as the width changes, and you can keep typing where you left off.

### Fixed

- Text in both layouts now previews the pixels that will appear in the drawing. Inserting a caption keeps its edges, spacing and line breaks in place, even when zoomed in.
- Restored Shift-Command shortcuts for Redo, Save As and Page Setup on Big Sur.

## [0.1.8] - 2026-12-18

### Changed

- New Intel and Apple Silicon releases require Apple notarization. Both the app and the disk image carry Apple’s ticket so macOS can verify them offline.

## [0.1.7] - 2026-12-18

### Added

- Both selection tools now have resize handles and a right-click menu. Shift-drag to leave a trail of copies.

### Fixed

- Pick color previews the color under the pointer and samples it on release. Changing Paper or Draw Opaque updates a floating selection immediately.
- Shift locks Pencil strokes and corrects the angle and length of Line and Polygon edges. Shift-dragged squares and circles fit the shorter side of the drag.
- Polygon ignores tiny starting drags, includes the last corner when closing near the start and follows the mouse button used for each corner.
- Pressing the other mouse button during a stroke cancels it without using an undo step.
- Curve always connects two separate endpoint clicks and keeps both bends available.
- Curve now bends farther on the first drag, uses square ends at wider settings and drops an unfinished preview when you change tools.
- Line, Pencil, Brush and Eraser follow the measured Windows 95 pixel edges more closely. Brush starts at 4 px and Airbrush starts with a 4 px radius.
- Rectangle, Ellipse and Rounded rectangle stop at the dragged boundary. Solid shapes use Paper. Polygon starts with a dragged edge and stays open until you close it.
- Free selection follows the inside of the traced boundary. Rectangular Select still includes both endpoints.
- The default palette uses the 28 measured swatch colors, including pure red, green and blue.

### Changed

- Click or drag to type directly on the canvas. Text starts at 8 pt, wraps and grows by a line as you type. Option-click opens the text sheet.
- Magnifier remembers the last enlargement, starting at 400%, and returns to the previous tool. The zoom controls, keyboard and trackpad still step through all five levels.

## [0.1.6] - 2026-12-17

### Fixed

- Free selection now follows your pointer and outlines the selected pixels. Dragging in an empty corner starts a new selection. The rectangular Select tool still moves the whole rectangle.
- Cutting or copying a free selection and pasting it in Paint4Mac preserves the shape, even with Draw Opaque enabled.

## [0.1.5] - 2026-12-17

### Changed

- Open drawings and export palettes with SwiftUI file panels. Save As keeps the four BMP color depths, and the paste sheet lets you enlarge the canvas, clip the image or cancel without changing the drawing.

### Fixed

- Paint4Mac now passes the Homebrew update token to the tap notification workflow after publication. Manual retries use the same path.

## [0.1.4] - 2026-12-17

### Added

- Zoom around the pointer with ⌘ and the mouse wheel or a two-finger pinch on the trackpad. Both gestures work with any drawing tool.
- The new [user guide](https://github.com/tidus4400/Paint4Mac/blob/v0.1.4/Documentation/UserGuide.md) covers all 16 tools, keyboard shortcuts, image formats and common editing tasks.
- Install Paint4Mac with `brew install --cask tidus4400/tap/paint4mac` and upgrade through Homebrew. The tap selects the correct download for Intel or Apple Silicon.

## [0.1.3] - 2026-12-16

### Changed

- CodeQL runs only on release tags. Signing and publication require both native Mac builds and successful scans of Swift, Python and GitHub Actions on the tagged commit.

### Removed

- Removed the commands for setting a drawing as centered or tiled desktop wallpaper.

## [0.1.2] - 2026-12-16

### Fixed

- Opening files from Finder reuses the editor. Opening the same file again keeps unsaved changes, selections and undo history.
- Canceling a large paste keeps the current tool and selection. Unreadable files and unfinished dialog drafts are protected during document changes.
- Undo, Redo, selection and view commands now track the current drawing on Big Sur. Secondary mouse events consistently draw in the background color.
- The 256-color BMP export picks the nearest shade on its gray ramp.

### Added

- Open PCX images and save a copy as BMP or PNG. Load and save Windows RIFF palettes in the Colors menu.
- Enter canvas dimensions in pixels, inches or centimeters. Draw with patterned grays in black-and-white mode and undo a size and color change together.
- View the bitmap without editor controls, collapse the text toolbar, preview a print and set a saved drawing as centered or tiled wallpaper.
- Test both Mac builds on every branch push, pull request and release tag. The release workflow checks the signed packages and repeats the Finder tests before publication.

## [0.1.1] - 2026-12-16

### Changed

- Choose a separate Intel or Apple Silicon download. Each DMG and ZIP contains an app and Swift runtime built only for that Mac’s processor. The app still supports macOS 11 and later.

## [0.1.0] - 2026-12-16

### Added

- Draw with 16 tools, including a pencil, brush, airbrush, color picker, fill, text, curves and shapes.
- Move and copy rectangular or free-form selections. Flip, rotate, stretch, skew and invert the selection or the whole drawing.
- Edit the 28-color palette, undo or redo three edits, and inspect pixels with up to 800% zoom and an optional grid.
- Open and save BMP and PNG files. Export monochrome, 16-color, 256-color or 24-bit BMPs.
- Use one universal app on both Intel and Apple Silicon Macs running macOS 11 or later.

### Fixed

- Included the Swift compatibility library so the editor starts on macOS Big Sur.
- Kept the drawing and undo history intact when canceling a window close.

### Known limitations

- Transparent PNGs open on a white background. PCX import and palette file exchange are still pending.

[0.1.11]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.11
[0.1.10]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.10
[0.1.9]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.9
[0.1.8]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.8
[0.1.7]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.7
[0.1.6]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.6
[0.1.5]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.5
[0.1.4]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.4
[0.1.3]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.3
[0.1.2]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.2
[0.1.1]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.1
[0.1.0]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.0

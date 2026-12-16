# Paint4Mac changelog

## Unreleased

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

[0.1.1]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.1
[0.1.0]: https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.0

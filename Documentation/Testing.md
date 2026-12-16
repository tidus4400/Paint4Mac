# Verification

## Automated checks

Run `swift test` with Xcode selected. The tests exercise bitmap bounds, all line directions, brushes, replacement erasing, spray bounds, flood fill, shapes, curves, masked selections, transforms and BMP encoding. BMP tests decode the resulting files independently with ImageIO, including odd widths and full palettes.

`Scripts/build.sh` produces one app containing native x86_64 and arm64 executables and the Swift concurrency library required on Big Sur. It checks the architecture list and verifies the nested code signature. GitHub Actions runs the unit tests and build on pull requests and pushes to main.

## Guest testing

Use a separate guest for each architecture. Transfer the whole app bundle, including its Frameworks directory. A read-only disk image is sufficient. There is no need to share a home folder or sign in to a cloud account.

1. Check `uname -m` and `sw_vers` in the guest. Launch the app. Expect a 640 × 480 white image with the pencil selected.
2. Open an odd-width 24-bit BMP with different colors at each corner. Check the orientation, add two strokes, invert, undo and redo. Save, quit, reopen and compare the pixels.
3. On a new image, select a color and flood fill. Pick a contrasting color, add two lines of text, save to BMP and open it again.
4. Invert the saved drawing. Try both ⌘W and the red window button, cancel each request, then undo. Confirm the full drawing and its undo history remain available.
5. Check both the keyboard and toolbar, selection movement, 4× grid and brush widths. Keep print tests and file association changes inside a disposable guest.

## Development coverage

The first development builds were exercised on macOS 11.7.11 under Intel emulation and macOS 27.3 in an Apple Silicon guest. On Intel, a 301 × 179 BMP was edited and saved. Reading back its pixels verified the inversion and pencil strokes. On Apple Silicon a filled canvas with multiline text was saved and reloaded. Canceling a close preserved the drawing and undo history. The pixel grid displayed at 400%.

This covers a subset of the tools. Physical Intel hardware, physical printing and exhaustive compatibility with every reference operation have not been tested.

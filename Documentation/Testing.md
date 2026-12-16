# Verification

## Automated checks

Run `swift test` with Xcode selected. The tests exercise bitmap bounds, all line directions, brushes, replacement erasing, spray bounds, flood fill, shapes, curves, masked selections, transforms and BMP encoding. BMP tests decode the resulting files independently with ImageIO, including odd widths and full palettes.

Run `Scripts/build.sh` to build both apps. To build just one, pass `Intel` or `AppleSilicon`. Each bundle contains one native executable and the matching Swift concurrency library required on Big Sur. The architecture reported for each file must match the guest.

| Guest | App to transfer | Expected architecture of both files |
| --- | --- | --- |
| Intel | `build/Intel/Paint4Mac.app` | `x86_64` only |
| Apple Silicon | `build/AppleSilicon/Paint4Mac.app` | `arm64` only |

The build script verifies each bundle’s version, architecture and code signature. To repeat these checks from the project directory, run the following commands.

```sh
Scripts/verify-app.sh build/Intel/Paint4Mac.app Intel
Scripts/verify-app.sh build/AppleSilicon/Paint4Mac.app AppleSilicon
```

GitHub Actions runs the unit tests and builds both apps on pull requests and pushes to main. Development artifacts from successful main builds remain available for 30 days.

## Guest testing

Use a separate guest for each architecture. Transfer the whole matching app bundle, including its Frameworks directory. A read-only disk image is sufficient. There is no need to share a home folder or sign in to a cloud account.

1. Check `uname -m` and `sw_vers` in the guest. Launch the app. Expect a 640 × 480 white image with the pencil selected.
2. Open an odd-width 24-bit BMP with different colors at each corner. Check the orientation, add two strokes, invert, undo and redo. Save, quit, reopen and compare the pixels.
3. On a new image, select a color and flood fill. Pick a contrasting color, add two lines of text, save to BMP and open it again.
4. Invert the saved drawing. Try both ⌘W and the red window button, cancel each request, then undo. Confirm the full drawing and its undo history remain available.
5. Check both the keyboard and toolbar, selection movement, 4× grid and brush widths. Keep print tests and file association changes inside a disposable guest.

## Development coverage

The original universal development builds were exercised on macOS 11.7.11 under Intel emulation and macOS 27.3 in an Apple Silicon guest. On Intel, a 301 × 179 BMP was edited and saved. Reading back its pixels verified the inversion and pencil strokes. On Apple Silicon a filled canvas with multiline text was saved and reloaded. Canceling a close preserved the drawing and undo history. The pixel grid displayed at 400%.

This covers a subset of the tools. Physical Intel hardware, physical printing and exhaustive compatibility with every reference operation have not been tested.

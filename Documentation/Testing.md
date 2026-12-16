# Verification

## Automated checks

Select Xcode and run `swift test` for the noninteractive Swift tests. Run `python3 -m unittest discover -s Tests/Release` for release checks. These use the system Ruby YAML parser to read the workflow. The graphical checks require a Mac with a desktop session. On a disposable Mac, use `PAINT4MAC_UI_TESTS=1 swift test --enable-code-coverage` for the full suite. Generate the same source coverage table as CI with `python3 Scripts/coverage.py "$(swift test --show-codecov-path)"`.

| Area | Checks |
| --- | --- |
| Drawing engine | Pixel bounds, all line directions and brush tips, replacement erasing, spray, flood fill against a reference implementation, shape outlines, curves, selection masks, resizing and transforms |
| Documents | Native Open Documents events, repeated requests, save/discard/cancel, failed writes, unreadable files, selection export, undo limits and dirty state |
| Formats | BMP depths decoded independently with ImageIO, PNG orientation and transparency, PCX rows and palettes, Windows RIFF palette files, monochrome patterns |
| Editor | All 16 tools, gesture previews, modifiers, history, text, temporary pasteboards, enlarged and clipped pastes, size conversions and dialog validation |
| Graphical session | Workspace, tool icons, editing sheets, canvas input, Command-scroll and pinch zoom around the pointer, marquee and grid rendering, close and quit cancellation, live menu actions and validation, print preview configuration |
| Packages | Native architecture, compatibility library, bundle metadata, license, icon and signature, real application launches via Launch Services |
| Release controls | Incorrect versions, duplicate or missing changelog entries, invalid dates, unsupported builds, release-tag CodeQL checks and signed download integrity |

No automated test submits a print job or writes to the general clipboard.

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

The [workflow](../.github/workflows/checks.yml) runs the regular tests on native Intel and Apple Silicon Macs for every branch push, pull request and version tag. Successful push builds retain development archives for 30 days.

Only pushes of `v*.*.*` tags add [CodeQL scans](Releasing.md#codeql-on-release-tags) for GitHub Actions, Python and Swift. Signing requires both native builds and all three analyses to pass on that tag’s commit. Two fresh Macs then verify the signed DMGs, compare each mounted app against its ZIP and repeat the Finder test on the extracted copy. Publication requires both signed-package checks and all three scans.

### Finder regression

Run this only in an isolated graphical session with no instance of Paint4Mac open. Replace `Intel` with `AppleSilicon` for an Apple chip.

```sh
Scripts/build.sh Intel
ditto -c -k --sequesterRsrc --keepParent build/Intel/Paint4Mac.app build/Paint4Mac-Intel-development.zip
Scripts/test-package.sh Intel build
```

The test launches the packaged app both empty and with a file. It opens BMP and PNG files again, including filenames with spaces and non-ASCII text. It checks the original process and visible window number, checks the title when macOS exposes it, and finally sends an unreadable file and checks for an alert. The last step catches an app that ignores file events. The test stops only its own instance. It uses no screen captures or Accessibility permissions.

To repeat the distribution checks on a Mac with matching hardware, place all four download packages and `SHA256SUMS.txt` under `dist` and run `Scripts/test-package.sh Intel dist --distribution` or the Apple Silicon equivalent.

## Guest testing

Use a separate guest for each architecture. Transfer the whole matching app bundle, including its Frameworks directory. A read-only disk image is sufficient. There is no need to share a home folder or sign in to a cloud account.

1. Check `uname -m` and `sw_vers` in the guest. Launch the app. Expect a 640 × 480 white image with the pencil selected.
2. Open an odd-width 24-bit BMP with different colors at each corner. Check the orientation, add two strokes, invert, undo and redo. Save, quit, reopen and compare the pixels.
3. On a new image, select a color and flood fill. Pick a contrasting color, add two lines of text, save to BMP and open it again.
4. Invert the saved drawing. Try both ⌘W and the red window button, cancel each request, then undo. Confirm the full drawing and its undo history remain available.
5. Check both the keyboard and toolbar, selection movement, 4× grid and brush widths. Keep print tests and file association changes inside a disposable guest.
6. Reopen the current drawing from Finder after a change. Check that the Window menu lists one editor. Open another drawing, cancel the prompt and check the undo history. Repeat and discard, then confirm that only the second drawing remains.
7. Open a PCX image and save to a fresh BMP. Try changing the Attributes units, undoing monochrome conversion, viewing the bitmap with ⌘F and exchanging a palette.
8. Zoom in on an off-center pixel with ⌘ and the mouse wheel, then zoom out. Repeat by spreading and pinching two fingers on a trackpad. Check that the pixel stays under the pointer until the canvas reaches an edge. Verify that zoom stops at 100% and 800%, ordinary scrolling pans a large image and ⌘Z still undoes the last edit.

## Development coverage

The original universal development builds were exercised on macOS 11.7.11 under Intel emulation and macOS 27.3 in an Apple Silicon guest. On Intel, a 301 × 179 BMP was edited and saved. Reading back its pixels verified the inversion and pencil strokes. On Apple Silicon a filled canvas with multiline text was saved and reloaded. Canceling a close preserved the drawing and undo history. The pixel grid displayed at 400%.

This covers a subset of the tools. Physical Intel hardware, physical printing and exhaustive compatibility with every reference operation have not been tested.

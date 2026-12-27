# Verification

## Before you start

Test the same revision on **Intel** and **Apple Silicon**. Run the commands below from the repository root with Xcode selected. Keep app launches and graphical tests inside isolated macOS guests or disposable CI runners.

## Before every commit

Run the selection and trackpad checks against the same proposed changes in both isolated guests, including for documentation commits. Rebuild if the tested source changes. Record the version, architecture and results for each guest before committing.

- Exercise both **Select** and **Free selection**. Run `EditorSelectionTests` and the graphical canvas tests. Check movement, duplication, mask boundaries, clearing, cancellation, undo and redo.
- Replay the full trackpad simulation through the canvas responder chain. Cover 34 magnification events, eight precise scroll events and a two-axis pan. Check gradual and fast zoom, reversal, cancellation, 100% and 800% limits, pointer drift, canvas edges and momentum. Keep the selection and undo history intact. `ViewTests.testTrackpadResponderReplay` and `ViewTests.testLegacyTrackpadResponderReplay` each run 174 assertions.
- Keep graphical events local to the test view. If either guest fails or is unavailable, resolve the issue before committing. A post-push run cannot replace these checks.

In each isolated guest with a graphical session and Xcode, run the focused suites or the full graphical suite below. Confirm that no cases were skipped. These tests are also part of both native jobs on every push and release tag.

```sh
PAINT4MAC_UI_TESTS=1 swift test --filter 'EditorSelectionTests|ViewTests'
```

As a visual check, trace an L at 100% and 800%. The live line should stay open until release. Move the L by one arm, then Option-drag to duplicate it. Copy and paste over a different color with **Draw Opaque** on. The empty corner should keep the destination color. Start a new drag in that corner, then repeat with **Select** and verify that the same drag moves the rectangle.

## Automated checks

For the noninteractive Swift tests and release checks, run

```sh
swift test
python3 -m unittest discover -s Tests/Release
```

The release checks use the system Ruby YAML parser. A plain `swift test` skips the tests that require a desktop session.

In each isolated graphical session with Xcode, run the full Swift suite and generate the same coverage table as CI.

```sh
PAINT4MAC_UI_TESTS=1 swift test --enable-code-coverage
python3 Scripts/coverage.py "$(swift test --show-codecov-path)"
```

### What the tests cover

| Area | Checks |
| --- | --- |
| Drawing engine | Pixel bounds, all line directions and brush tips, replacement erasing, spray, flood fill against a reference implementation, shape outlines, curves, selection masks, resizing and transforms |
| Documents | Native Open Documents events, repeated requests, save/discard/cancel, failed writes, unreadable files, selection export, undo limits and dirty state |
| Formats | BMP depths decoded independently with ImageIO, PNG orientation and transparency, PCX rows and palettes, Windows RIFF palette files, monochrome patterns |
| Editor | All 16 tools, gesture previews, modifiers, history, text, temporary pasteboards, enlarged and clipped pastes, size conversions and dialog validation |
| Graphical session | Workspace, tool icons, editing and paste sheets, BMP depth picker, canvas input, Command-scroll and pinch zoom around the pointer, partial grid and marquee redraws, close and quit cancellation, live menu actions and validation, print preview configuration |
| Packages | Native architecture, compatibility library, bundle metadata, license, icon and signature, real application launches via Launch Services |
| Release controls | Incorrect versions, duplicate or missing changelog entries, invalid dates, unsupported builds, release-tag CodeQL checks and signed download integrity |

No automated test submits a print job or writes to the general clipboard.

## Build and verify both apps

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

### GitHub Actions

The [workflow](../.github/workflows/checks.yml) runs the regular tests on native Intel and Apple Silicon Macs for every branch push, pull request and version tag. Successful push builds retain development archives for 30 days.

Only pushes of `v*.*.*` tags add [CodeQL scans](Releasing.md#codeql-on-release-tags) for GitHub Actions, Python and Swift. Signing requires both native builds and all three analyses to pass on that tag’s commit. After approval, the [signing job](Releasing.md#review-and-publish) submits both apps and disk images to Apple. Development builds skip notarization. Two fresh native Macs then run the distribution checks below without access to signing credentials. Publication requires both signed-package checks and all three scans.

## Finder regression

Run this in each isolated graphical session with no instance of Paint4Mac open. The following commands select the package matching the current test system.

```sh
case "$(uname -m)" in
    x86_64) target=Intel ;;
    arm64) target=AppleSilicon ;;
    *) echo "Unsupported Mac architecture" >&2; exit 1 ;;
esac
Scripts/build.sh "$target"
ditto -c -k --sequesterRsrc --keepParent "build/$target/Paint4Mac.app" "build/Paint4Mac-$target-development.zip"
Scripts/test-package.sh "$target" build
```

The test launches the packaged app both empty and with a file. It opens BMP and PNG files again, including filenames with spaces and non-ASCII text. It checks the original process and visible window number, checks the title when macOS exposes it, and finally sends an unreadable file and checks for an alert. The last step catches an app that ignores file events. The test stops only its own instance. It uses no screen captures or Accessibility permissions.

### Distribution checks

Use a clean checkout of the matching tag in each isolated guest or disposable runner. Place both DMGs, both ZIPs and `SHA256SUMS.txt` from the same notarized release in `dist/`. Run only the command for that Mac.

| Mac | Command |
| --- | --- |
| Intel | `Scripts/test-package.sh Intel dist --distribution` |
| Apple Silicon | `Scripts/test-package.sh AppleSilicon dist --distribution` |

Check that the hashes, signatures, stapled tickets and Gatekeeper assessments pass. The test compares the mounted app with the extracted copy and runs the Finder regression on the extracted app. Record the results separately for each architecture. Older releases without tickets will fail the notarization checks.

For a first-launch check, download each package format in a fresh guest using a browser. Keep the download’s quarantine attributes. Disconnect the guest from the network before opening the DMG or extracting the ZIP. Copy the app to Applications and open it. A normal first-open confirmation is fine. Record any block and its exact message without overriding Gatekeeper. Restore the guest snapshot before trying the other format.

## Guest testing

Use a separate guest for each architecture. See the [user guide](UserGuide.md) for the controls and expected behavior. Transfer the whole matching app bundle, including its Frameworks directory. A read-only disk image is sufficient. There is no need to share a home folder or sign in to a cloud account.

1. Check `uname -m` and `sw_vers` in the guest. Launch the app. Expect a 640 × 480 white image with the pencil selected.
2. Open an odd-width 24-bit BMP with different colors at each corner. Check the orientation, add two strokes, invert, undo and redo. Save, quit, reopen and compare the pixels.
3. On a new image, select a color and flood fill. Pick a contrasting color, add two lines of text, save to BMP and open it again.
4. Invert the saved drawing. Try both ⌘W and the red window button, cancel each request, then undo. Confirm the full drawing and its undo history remain available.
5. Check both the keyboard and toolbar, selection movement, 4× grid and brush widths. Keep print tests and file association changes inside a disposable guest.
6. Reopen the current drawing from Finder after a change. Check that the Window menu lists one editor. Open another drawing, cancel the prompt and check the undo history. Repeat and discard, then confirm that only the second drawing remains.
7. Open a PCX image and save to a fresh BMP. Try changing the Attributes units, undoing monochrome conversion, viewing the bitmap with ⌘F and exchanging a palette.
8. Zoom in on an off-center pixel with ⌘ and the mouse wheel, then zoom out. Repeat by spreading and pinching two fingers on a trackpad. Check that the pixel stays under the pointer until the canvas reaches an edge. Verify that zoom stops at 100% and 800%, ordinary scrolling pans a large image and ⌘Z still undoes the last edit.
9. Cancel **Open** with unsaved edits. Choose **Paste From…** and insert an image larger than the drawing. Try **Cancel**, **Keep Size** and **Enlarge** separately. Undo each accepted paste in one step. Use **Save As…** to select each BMP depth, including a canceled attempt.
10. Use **Save Colors…** to export a temporary palette. Change a swatch, then reload the saved palette. Check the original colors return and the document stays open. Repeat with the color box hidden. On Big Sur, check the **Insert** button and palette instructions in the older file panels.

### Sandboxed file saves

In each isolated guest, test a copy of the app signed with App Sandbox and user-selected file read/write access. Use temporary BMP and PNG files outside the app container. For each format, use fresh paths for the following checks so an earlier file grant cannot mask a failure.

1. Choose **File → Open**. Invert the colors and press **⌘S**. Check that the edited marker clears and independently verify the saved pixels. Invert and save again to check that the next write still works after the first atomic replacement.
2. Edit again and use **⇧⌘S** to save a copy. Change it and press **⌘S**. Verify that only the copy changed.
3. Quit and use Finder to open a different image. Edit and press **⌘S**. Repeat with another file while the app is running. Check the saved pixels in both files.

### Legacy Mode

In each disposable Mac guest, start with the Mac layout and choose **View → Legacy Mode**. Check the following against the [measured workspace](Behavior.md#windows-95-workspace-measurements).

1. At a window size of 640 × 452 points, check the blue title strip, six menu headings, two-column toolbox, color box and three status fields. The first canvas pixel should be at (66,47). Check both scrollbar arrows and dragging the thumbs.
2. Select all 16 tools. Check the presets, clicked and right-clicked colors, double-click editing, **Options → Draw Opaque**, movable Fonts and Thumbnail panels and **View → Zoom → Custom…**. Type underlined text, insert it and undo.
3. Resize a 100 × 80 image using each of the three solid handles. Check Escape before release, background fill on enlargement and undo after a crop. A selection hides the canvas handles.
4. With an edited selection at 4×, turn Legacy Mode off in the in-window View menu. Check the same image, selection, zoom and history. Repeat with the Mac menu bar, quit and relaunch to verify the preference. Check the title buttons including canceling close with unsaved edits.
5. Run the Finder regression in both layouts. The custom drawing area and menu strip must leave native document handling, file panels and keyboard shortcuts working.

For the [tool buttons](Behavior.md#tool-buttons), hold Brush, release it and press it again. Its symbol moves two points right and down while held and one point when selected. The checkered background appears only after release. Repeat with Line. Check that the pencil and eyedropper tips mark the pixel under the pointer.

`ViewTests.testLegacyToolIconsReplicatePixelsAtIntegerScales` renders all 16 raised and selected buttons at 1×, 2× and 4×. It compares each face with the original Paint4Mac drawing over silver or the selection checker, including the one-pixel shift on selection. It also checks every enlarged pixel block across each 25 × 25 button for uniform color.

#### Legacy pointers

Check the [observed canvas pointers](Behavior.md#canvas-pointers) on white, black and colored drawings. Repeat at 100%, 200%, 400%, 600% and 800%.

1. Choose each tool. Use the status bar to check that the pencil and dropper tips target the intended pixel. The fixed pointers and crosshair arms should keep their screen size. Text uses a crosshair until editing starts.
2. With red ink and green paper, hover and right-drag with each brush tip. Check that the stamp snaps to the same pixels as a click. Change eraser sizes. Its border stays one point thick. Pan and pinch under a stationary pointer, then leave the drawing. Check for trails and stray marks.
3. At actual size, move Magnifier against each edge. Check the preview against the area visible after clicking. The frame should disappear when enlarged.
4. Move over a selection, each grip and an empty notch in a free-form selection. Repeat with an active text box. Switch back to the Mac layout after the edit and check that all Legacy previews disappear.

`LegacyTests` checks pointer dimensions, hotspots, tip positioning and magnifier bounds. `ViewTests.testLegacyPointerTipsAndRetinaImages` exercises both layouts and the 1× and 2× cursor representations at all five zoom levels. The preview and selection tests check rendered pixels, right-button color, history, masked hit testing and resize directions.

## Development coverage

The [zoom feature test run](https://github.com/tidus4400/Paint4Mac/actions/runs/49927824839) passed all 127 Swift tests, 10 release checks and the packaged Finder tests on each native architecture. A temporary runner also exercised all nine graphical cases in each local guest, including wheel input and simulated pinch deltas on a scrolled canvas.

| Local guest | Results |
| --- | --- |
| Intel emulation, macOS 11.7.11 | All nine graphical cases and the packaged Finder checks passed. |
| Apple Silicon, macOS 27.3 | All nine graphical cases passed. |

The gesture tests check zoom levels and pointer position using synthetic input. Check the speed and feel separately with a physical mouse and trackpad.

### Earlier manual checks

The original universal development builds were exercised on macOS 11.7.11 under Intel emulation and macOS 27.3 in an Apple Silicon guest. On Intel, a 301 × 179 BMP was edited and saved. Reading back its pixels verified the inversion and pencil strokes. On Apple Silicon a filled canvas with multiline text was saved and reloaded. Canceling a close preserved the drawing and undo history. The pixel grid displayed at 400%.

This covers a subset of the tools. Physical Intel hardware, physical printing and exhaustive compatibility with every reference operation have not been tested.

## Windows 95 tool comparisons

The [observation table](Behavior.md#windows-95-tool-observations) records how to repeat the checks. Run the fixed fixtures without a Windows installation or a graphical session.

```sh
swift test --filter 'WindowsRasterTests|WindowsCurveTests|StrokeReferenceTests|Windows95ShapeTests|WindowsToolTests|WindowsInputTests|EditorGestureTests'
```

- `WindowsRasterTests` checks 227 shape samples and 143 stroke samples, including repeated gestures, on white tiles. Each fixture starts with the two coordinate pairs. The remaining fields describe every black row run. The comparison includes blank rows and the area outside the expected shape.
- `WindowsCurveTests` checks 30 complete pixel maps across both bends of 15 curves, including loops and all five widths. `StrokeReferenceTests` and `Windows95ShapeTests` check brush and eraser sheets, polygon previews, closing edges and fill styles.
- `WindowsInputTests` replays the [second pass through the other 15 tools](Behavior.md#press-drag-and-release-checks). Compare the press, each intermediate movement, release and history separately. Include stationary releases, a release with a new position, a second button during a drag and separate clicks between edges.
- In each guest, `ViewTests` also sends AppKit events near pixel edges at 100% and 800%, checks sampling on release and canceled spray, exercises all eight resize handles with each selection tool and validates the selection menu. As a manual check, change Paper and Draw Opaque after moving a selection, then Shift-drag it and undo once.
- `WindowsToolTests` and `EditorGestureTests` replay tool choices, buttons, pointer motion, selection masks, document history and draft handling. Airbrush checks the tap limit and radius. A repeatable random stream in `StrokeReferenceTests` verifies that the spray can reach each rim. Text checks box dimensions, ink counts, line spacing, wrapping, color changes, cancellation and undo with the installed Mac fonts.
- In both isolated Mac guests, run `ViewTests` as described above. The graphical cases exercise separate Curve clicks and a held drag through AppKit at 100% and 800%, including input near a pixel edge. They also check that a held Airbrush adds ink and stops on release, and that typing two lines in a dragged text box survives a zoom change before switching tools.
- In both layouts at 100% and 800%, hover over the four text box borders, all eight handles and the text. Expect a four-way move arrow between handles, horizontal or vertical arrows at the side handles, matching diagonals at the corners and an I-beam over the text. Repeat after scrolling.
- Select a word and drag each border. Check that the box and text move together, stop at the canvas edges and retain the selection. Narrow the box to wrap a line, then replace the word. Try moving a box up from the bottom to reveal clipped lines. Press Escape during a move or resize to restore the previous bounds. With opaque and transparent backgrounds, insert with ⌘Return and check that only the destination changed. Undo once to restore the drawing.
- Repeat the [two-line Arial sample](Behavior.md#text-measurements) at 8 and 16 pt in both layouts. Zoom from 100% to 400% and back with a word selected. Check the caret and selection stay on the word. Deselect it, click outside and compare the lettering before and after insertion, excluding the caret, frame and handles. The pixels and line breaks should stay fixed. `ViewTests` compares the box interior at both zooms. `EditorTextTests` checks line placement, wrapping and solid colors using the installed fonts. Individual glyph shapes can differ from Windows.
- In a black-and-white drawing, choose two gray patterns for Ink and Paper. Move the box one pixel and check that the pattern lines up with the canvas after insertion. Repeat with Draw Opaque off.

For Curve, use the thinnest pen and clear the canvas between checks. Compare x = 10 to x = 70 on row 30. A held drag leaves 60 pixels. Separate clicks leave 61 pixels and two bends to place. For the 46-pixel [Windows loop preview](Behavior.md#curve-clicks-and-drags), drag from x = 10 to x = 70 and back to x = 10 before releasing, then click x = 70. Check Escape during each draft and one undo after completion.

To extend the fixtures, first record the actions and results in a disposable Windows 95 guest. Measure original drawings after the pointer has left the canvas. Check repeated runs and both drag directions. Record any differences before changing the implementation. Keep reference application images, guest files and local automation out of Git.

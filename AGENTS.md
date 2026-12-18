# Paint4Mac agent guide

These instructions apply throughout the repository. Start with [README.md](README.md) for the current feature set and [CONTRIBUTING.md](CONTRIBUTING.md) for the clean-room process.

## Scope and compatibility

- Paint4Mac is an independent, MIT-licensed macOS bitmap editor. Use the [Windows 95 behavior notes](Documentation/Behavior.md), public format specifications and original fixtures. Keep observation separate from implementation. Record new observations through the reference UI in a disposable guest. Never inspect or copy proprietary code, program resources or artwork.
- The reference describes Windows behavior. Follow current project decisions when they differ. Desktop wallpaper commands are intentionally out of scope for now.
- Support macOS 11 and later. Prefer SwiftUI for new interface work. Use availability checks and a Big Sur fallback for newer APIs.
- Ship separate Intel (`x86_64`) and Apple Silicon (`arm64`) apps. Each executable and its bundled Swift concurrency library must contain only the target architecture. Keep the two downloads separate.

## Where to make changes

- [Sources/PaintCore](Sources/PaintCore) contains the drawing engine and BMP and PCX codecs. Keep it independent of the UI. Pixels are row-major from the top left. Canvas colors use `0xFFRRGGBB`. Zero marks a masked selection pixel even in opaque mode. Check `Bitmap.isValidSize` before allocating from file or user input.
- [Sources/Paint4Mac](Sources/Paint4Mac) contains the app. SwiftUI owns `Workspace`, the toolbox, palette and editing sheets. Keep validation and draft changes in `DialogDraft.swift`. AppKit handles window ownership, live menu validation and precise canvas input in `PaintApp.swift`, `PaintMenu.swift` and `Canvas.swift`.
- In `Editor.swift`, a completed gesture produces one undo step. Keep three levels of history. Restore monochrome mode before assigning pixels because `image.didSet` applies that mode. Render moving selections from their underlay to avoid leaving trails.
- Keep one window and one editor. Route Finder requests through `openExternal` in `Files.swift`. Reopening the current file must preserve edits and history. Cancel must stop a batch. Protect unfinished drafts during open, close and quit. Preserve the document URL and save point when exporting a selection.
- Keep SwiftUI file panels attached to the workspace in `FilePanels.swift`. Check `canPresent` before replacing a document or starting another panel. SwiftUI resets the importer binding before completion and on cancellation. Keep the labeled panel fallback on macOS 11–13, and retain synchronous save decisions for close, quit and batches of Finder requests.

## Build and test

Run from the repository root on a Mac with Xcode selected and Python 3 available.

```sh
swift test
python3 -m unittest discover -s Tests/Release
Scripts/build.sh
Scripts/release-notes.py
git diff --check
```

Before every commit, including documentation changes, run the selection tests for both tools and the full trackpad simulation in the isolated Intel Big Sur and Apple Silicon VMs. Test the exact changes to be committed. Require both guests to pass. Follow [Testing.md](Documentation/Testing.md#before-every-commit) and report the two results separately.

Always test both versions of each app change. Run the Swift suite, graphical checks and packaged Finder tests on Intel (`x86_64`) and Apple Silicon (`arm64`) using the same revision. When testing locally in a VM, exercise the change in both guests. Report results for each architecture separately.

`Scripts/build.sh` compiles both bundles and verifies signatures and architectures. Pass `Intel` or `AppleSilicon` for a targeted rebuild while iterating. SwiftPM runs the unit tests. The packaging script invokes `swiftc` directly, so check both build paths when changing sources, resources or dependencies.

Add regression coverage alongside the affected code in [Tests/PaintCoreTests](Tests/PaintCoreTests) or [Tests/Paint4MacTests](Tests/Paint4MacTests). Use `FileActions`, temporary files and private pasteboards to avoid changing user data.

Run graphical tests and launch the app only in isolated macOS guests or disposable CI runners. A plain `swift test` skips graphical checks. In a guest with a graphical session and Xcode, use `PAINT4MAC_UI_TESTS=1 swift test --enable-code-coverage`. Follow [Testing.md](Documentation/Testing.md) for the packaged Finder test and guest checklist. Check both cold and warm opens, cancellation and menu shortcuts. Report skipped checks and the systems tested.

## Changes and releases

- Document user-visible changes under `Unreleased` in [CHANGELOG.md](CHANGELOG.md). Keep dated entries intact. Update the README and test instructions when behavior or commands change.
- The [workflow](.github/workflows/checks.yml) runs both native Mac test jobs on branch pushes, pull requests and version tags. Keep default CodeQL scanning disabled. Only pushes of `v*.*.*` tags run advanced CodeQL for GitHub Actions, Python and Swift. Signing requires both builds and all three scans on the tagged commit. Publication requires those scans and both signed-package checks.
- For a requested release, follow [Releasing.md](Documentation/Releasing.md). Tag the tested commit on main. Keep Developer ID signing in the protected `macos-signing` environment. Signing and notarization are separate. The protected job notarizes both signed apps and disk images before publication.
- Keep Homebrew distribution in [tidus4400/homebrew-tap](https://github.com/tidus4400/homebrew-tap). Follow the [Homebrew release checks](Documentation/Releasing.md#homebrew) if the DMG names, signing team or package format change.
- Keep credentials, VM images, guest account details, personal paths and generated builds out of Git.

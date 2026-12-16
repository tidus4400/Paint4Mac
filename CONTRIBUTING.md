# Contributing to Paint4Mac

[Build from source](README.md#build-from-source) · [User guide](Documentation/UserGuide.md) · [Testing](Documentation/Testing.md) · [Releasing](Documentation/Releasing.md)

## Clean-room development

We use a white-room process to keep the implementation independent.

1. An observer interacts with a legitimately installed copy through its normal user interface. The observer records the initial conditions, actions, and observable results in their own words. Include the environment when it affects the result.
2. An implementer works from those written observations, public platform and file format interfaces, and original design choices. Keep observations and implementation separate. Identify intentional Mac adaptations.
3. A tester recreates the actions using original sample images and checks the result in each guest. Record any differences between the builds and the reference.

Do not inspect or submit proprietary source, disassembly, application internals, extracted resources, artwork or screenshots from the reference application, translations of its code, guest disks or installation media. Use original artwork or system-provided controls and symbols at runtime. Keep VM configuration, credentials, and host paths outside Git.

When reporting a discrepancy, describe what you did, the expected result, what Paint4Mac did, and which guest and build you used. If a detail has not been observed, label it as a hypothesis.

## Development

Use a Mac with Xcode selected and a Swift toolchain that supports the [Swift 5.9 package manifest](Package.swift). The app has no third-party dependencies. Python 3 and the system Ruby are used for release checks.

- [PaintCore](Sources/PaintCore) implements bitmap operations and the BMP and PCX codecs.
- [Paint4Mac](Sources/Paint4Mac) uses SwiftUI for the workspace, palette, tools and dialogs. AppKit handles the editor window, menus, pointer events and pixel rendering.
- The [test suite](Tests) covers the drawing engine, editor, packaged apps and release workflow.

From the repository root, run the following checks before submitting a change.

```sh
swift test
python3 -m unittest discover -s Tests/Release
Scripts/build.sh
Scripts/release-notes.py
git diff --check
```

Swift Package Manager runs the unit tests. The build script invokes `swiftc` directly and verifies the two separate app bundles. A plain `swift test` skips graphical checks.

### Run a development build

Transfer the whole matching app bundle to an isolated macOS guest. From the directory containing the copied app, run

```sh
open ./Paint4Mac.app
```

Use a separate guest for each architecture. Test the same revision on Intel and Apple Silicon and include both results with your change. Follow the [verification guide](Documentation/Testing.md) for graphical and packaged Finder tests. Launch development builds only in isolated guests or disposable CI runners.

## Changelog

For a user-visible change, add a short bullet under `Unreleased` in [CHANGELOG.md](CHANGELOG.md). Group changes under Added, Changed or Fixed, and describe the effect on someone using Paint4Mac. Keep existing release entries intact. Follow [the release checklist](Documentation/Releasing.md) when preparing a version.

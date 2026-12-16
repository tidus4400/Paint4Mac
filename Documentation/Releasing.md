# Releasing Paint4Mac

[GitHub Releases](https://github.com/tidus4400/Paint4Mac/releases) holds one DMG, ZIP and SHA-256 file per published version. Both packages contain the same universal app. The latest download links in the README follow the newest release.

## Prepare a version

1. Edit `CFBundleShortVersionString` in `Resources/Info.plist` and increment the integer `CFBundleVersion`. For example, the first build of 0.1.0 uses build number 1.
2. Keep `## Unreleased` at the top of `CHANGELOG.md`. Move the changes for this version to the next section, using a heading such as `## [0.1.0] - 2026-12-16`. Add the version link at the end of the file. The section becomes the release notes.
3. Run `Scripts/release-notes.py v0.1.0` with the intended tag, then commit the version and changelog together. Push to main and check [the Mac build](https://github.com/tidus4400/Paint4Mac/actions/workflows/checks.yml).
4. Tag the tested commit. Substitute the next version each time. Published versions keep their original tags and assets.

```sh
git tag -a v0.1.0 -m "Paint4Mac 0.1.0"
git push origin refs/tags/v0.1.0
```

## Review and publish

The tag workflow checks that the commit is on main and the tag matches the app and changelog. It runs the tests, builds both architectures and verifies the extracted archive. A successful push to main also keeps a development build under Actions for 30 days.

Review the tag, source changes and workflow before approving **macos-signing** in the Actions run. Only the signing job uses that environment. It signs the embedded Swift runtime, app and disk image with Developer ID and a secure timestamp. The signing keychain is temporary. A separate job verifies the checksums and tag, then publishes the release with the matching changelog entry. A signing failure stops publication. Inspect a failed run and retry it after fixing the cause. Never move a published tag.

## Verify the downloads

Download all three files from a release into a new directory and run these commands from that directory.

```sh
shasum -a 256 -c SHA256SUMS.txt
hdiutil verify Paint4Mac.dmg
codesign --verify --strict Paint4Mac.dmg
ditto -x -k Paint4Mac.zip extracted
codesign --verify --deep --strict --all-architectures extracted/Paint4Mac.app
codesign --display --verbose=4 extracted/Paint4Mac.app
xcrun lipo -archs extracted/Paint4Mac.app/Contents/MacOS/Paint4Mac
```

Look for a Developer ID Application authority, a timestamp, hardened runtime, and both x86_64 and arm64. Test first launch and the [editing workflow](Testing.md) in isolated guests.

## Signing configuration

The repository owner manages the **macos-signing** environment. Keep required review and a tag-only `v*.*.*` deployment policy enabled. To rotate the signing identity, update its two environment secrets together following [GitHub’s certificate guide](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications).

- `BUILD_CERTIFICATE_BASE64` holds the Base64-encoded password-protected PKCS#12 export of the Developer ID Application identity.
- `P12_PASSWORD` unlocks the export. The runner generates its own temporary keychain password.

Paint4Mac uses no restricted entitlements and needs no provisioning profile. [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) is a separate step. This workflow does not submit the app to Apple’s notary service.

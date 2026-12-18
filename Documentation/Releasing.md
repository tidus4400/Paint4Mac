# Releasing Paint4Mac

Starting with v0.1.1, each [GitHub release](https://github.com/tidus4400/Paint4Mac/releases) includes four packages and one `SHA256SUMS.txt` covering all four. Keep the filenames stable so the [README download links](../README.md#download) follow the latest release.

| Target | Disk image | ZIP archive | App and Swift runtime |
| --- | --- | --- | --- |
| Intel | `Paint4Mac-Intel.dmg` | `Paint4Mac-Intel.zip` | `x86_64` only |
| Apple Silicon | `Paint4Mac-AppleSilicon.dmg` | `Paint4Mac-AppleSilicon.zip` | `arm64` only |

The two packages for each target contain the same app. Preserve the original universal packages and links for [v0.1.0](https://github.com/tidus4400/Paint4Mac/releases/tag/v0.1.0).

## Prepare a version

1. Edit `CFBundleShortVersionString` in `Resources/Info.plist` and increment the integer `CFBundleVersion`. Both apps use the same version and build number.
2. Keep `## Unreleased` at the top of `CHANGELOG.md`. Move the changes for this version to the next section, using a heading such as `## [0.1.1] - 2026-12-16`. Add the version link at the end of the file. The section becomes the release notes.
3. Review the [README](../README.md) and [user guide](UserGuide.md). Update any development-only labels for features included in this release and confirm the installation links match the filenames above.
4. Run `Scripts/release-notes.py v0.1.1` with the intended tag, then commit the version, changelog and documentation together. Push to main and check [both Mac builds](https://github.com/tidus4400/Paint4Mac/actions/workflows/checks.yml).
5. Tag the tested commit. Substitute the next version each time. Published versions keep their original tags and assets.

```sh
git tag -a v0.1.1 -m "Paint4Mac 0.1.1"
git push origin refs/tags/v0.1.1
```

## CodeQL on release tags

Pushing a tag matching `v*.*.*` starts the [release workflow](../.github/workflows/checks.yml). Its advanced CodeQL matrix runs three jobs for GitHub Actions, Python and Swift. The Swift job runs `swift build --arch arm64` under CodeQL and reports progress in the job log.

Check that both [native Mac builds](Testing.md) and all three CodeQL jobs pass on the exact tagged commit before approving signing. The workflow uses the results from that tag run directly. Default CodeQL scanning is disabled. Branch pushes, including pushes to `main`, and pull requests run the regular tests only.

## Review and publish

The tag workflow checks that the commit is on main and the tag matches the app and changelog. Each architecture runs the [complete suite](Testing.md) on its own Mac, builds with `Scripts/build.sh` and exercises the extracted archive through Launch Services. Successful pushes to main also keep development artifacts in Actions for 30 days.

Review the tag, source changes and workflow before approving **macos-signing** in the Actions run. Approval authorizes Developer ID signing and submission to Apple. Only the signing job can access the [signing and notarization credentials](#signing-configuration).

For each architecture, [the release script](../Scripts/sign-release.sh) performs these steps on the tested build.

1. Sign the bundled Swift runtime, then the app, with Developer ID, hardened runtime and a secure timestamp. Verify both signatures and architectures.
2. Submit a temporary ZIP of the signed app to Apple. Once accepted, attach Apple’s ticket to the app with `xcrun stapler staple` and check it with `xcrun stapler validate`.
3. Create and sign the DMG containing that app. Submit the signed DMG separately, then attach and validate its own ticket.
4. Create the public ZIP from the same stapled app. The ticket goes on the app inside the archive. Keep the temporary submission ZIP private.

For each of the four submissions, the script runs `xcrun notarytool submit`, logs the submission ID, then runs `xcrun notarytool wait` with that ID. It waits up to 60 minutes per submission and requires an explicit `Accepted` result before stapling. The temporary signing keychain stays locked while Apple processes each submission.

The script computes `SHA256SUMS.txt` only after all four downloads are final. Two fresh native Macs with read-only repository access run the [distribution checks](Testing.md#distribution-checks). Publication requires both checks and all three CodeQL jobs to pass. Only the publication job can write releases. It verifies checksums and the tag again before creating the release with the matching changelog entry.

If any submission fails or times out, check the signing log for the affected package and submission ID. Use Apple’s [notarization troubleshooting guide](https://developer.apple.com/documentation/security/resolving-common-notarization-issues) to investigate. Resolve the cause before retrying. Never skip a failed check or move a published tag.

## Homebrew

After successful publication, the [release job](../.github/workflows/checks.yml) calls [the tap notification workflow](../.github/workflows/dispatch-tap.yml) to request an update on the tap’s main branch. The [tap updater](https://github.com/tidus4400/homebrew-tap/actions/workflows/update.yml) independently selects the latest stable release. It compares both DMGs with GitHub's SHA-256 digests and `SHA256SUMS.txt`, then tests installation, signatures, architecture, audit and removal on native Apple Silicon and Intel Macs before publishing. Keep the two disk image names and the checksum file stable. Changes to cask metadata belong in the [tap template](https://github.com/tidus4400/homebrew-tap/blob/main/Scripts/paint4mac.rb.in).

The `homebrew-tap` environment is restricted to version tags and `main` for retries. Keep `HOMEBREW_TAP_DISPATCH` in that environment. Use a fine-grained token for `tidus4400/homebrew-tap` with Actions read and write and the required read-only metadata permission. It needs no Contents write access. Never share the Apple signing environment with this job.

With **No expiration** selected, the token needs no scheduled renewal. GitHub [revokes tokens after a year of inactivity](https://docs.github.com/en/authentication/keeping-your-account-and-data-secure/token-expiration-and-revocation#token-expired-due-to-lack-of-use). After replacing the token, update the environment secret and run the manual retry below.

Both the release job and [manual retry](../.github/workflows/homebrew.yml) must [pass the environment secret by name](https://docs.github.com/en/actions/how-tos/reuse-automations/reuse-workflows). Keep the token required in the reusable workflow and check for an empty value before dispatch. The protected environment holds the only copy needed by Actions.

To retry from Paint4Mac, run **Notify Homebrew tap** on `main` or use the following command. The updater does nothing when the version, hashes and template are already current.

```sh
gh workflow run homebrew.yml --repo tidus4400/Paint4Mac --ref main
```

There is no scheduled check. If notification fails, the app release is already public. Check the secret mapping and environment, fix the cause and retry from Paint4Mac. Follow the run URL in the job log to confirm both tap installation tests and publication. Check the [live cask](https://github.com/tidus4400/homebrew-tap/blob/main/Casks/paint4mac.rb) against the release version and both DMG hashes.

## Verify the downloads

Download all five files from the same notarized release into an empty directory. With Xcode selected, run these checks from that directory. Releases published before notarization may lack tickets.

```sh
(
    set -e
    shasum -a 256 -c SHA256SUMS.txt
    for target in Intel AppleSilicon; do
        expected=x86_64
        if [ "$target" = AppleSilicon ]; then expected=arm64; fi
        hdiutil verify "Paint4Mac-$target.dmg"
        codesign --verify --strict "Paint4Mac-$target.dmg"
        xcrun stapler validate "Paint4Mac-$target.dmg"
        mkdir -p "extracted/$target"
        ditto -x -k "Paint4Mac-$target.zip" "extracted/$target"
        app="extracted/$target/Paint4Mac.app"
        codesign --verify --deep --strict "$app"
        xcrun stapler validate "$app"
        for file in "$app/Contents/MacOS/Paint4Mac" "$app/Contents/Frameworks/libswift_Concurrency.dylib"; do
            codesign --display --verbose=4 "$file"
            test "$(xcrun lipo -archs "$file")" = "$expected"
        done
    done
)
```

Look for a Developer ID Application authority, a timestamp and hardened runtime on both the executable and library. Test first launch and the [editing workflow](Testing.md) in the matching isolated guests.

## Signing configuration

The repository owner manages the **macos-signing** environment. Keep required review and a tag-only `v*.*.*` deployment policy enabled. To rotate the signing identity, update its two environment secrets together following [GitHub’s certificate guide](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications).

- `BUILD_CERTIFICATE_BASE64` holds the Base64-encoded password-protected PKCS#12 export of the Developer ID Application identity.
- `P12_PASSWORD` unlocks the export. The runner generates its own temporary keychain password.

Paint4Mac uses no restricted entitlements and needs no provisioning profile. [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) uses a separate App Store Connect team API key.

### Configure notarization

1. In [App Store Connect](https://appstoreconnect.apple.com/), open **Users and Access → Integrations → App Store Connect API → Team Keys** for the signing team. Use a dedicated key with the Developer role. Follow [Apple’s API key guide](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api) when creating or rotating the key.
2. Download the private `.p8` file once and store it securely outside the checkout. Record its Key ID and the team’s Issuer ID.
3. In the Paint4Mac repository, open **Settings → Environments → macos-signing**. Add the three environment secrets below alongside the existing signing secrets. Leave the Homebrew environment unchanged.

| Environment secret | Value |
| --- | --- |
| `APPLE_API_KEY_BASE64` | Base64 encoding of the complete `.p8` file |
| `APPLE_API_KEY_ID` | Key ID for that file |
| `APPLE_API_ISSUER_ID` | Issuer ID from Team Keys |

The runner decodes the key in a private temporary directory and removes it with the temporary signing keychain on exit. Keep the key and its Base64 value out of Git, logs and artifacts. Missing credentials stop the release before publication. Branch and pull request checks need no Apple credentials.

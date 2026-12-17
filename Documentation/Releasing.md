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

Review the tag, source changes and workflow before approving **macos-signing** in the Actions run. Only the signing job uses that environment. For each architecture it signs the embedded Swift runtime, app and disk image with Developer ID and a secure timestamp. The signing keychain is temporary. Two fresh native Macs with read-only repository access verify the signed artifacts, compare the app in each DMG and ZIP, and run the external-open regression against each signed app. Publication requires both signed-package checks and all three CodeQL jobs to pass. The publication job verifies checksums and the tag again before creating the release with the matching changelog entry. Only that job can write releases. Inspect a failed run and retry it after fixing the cause. Never move a published tag.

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

Download all five files from the same release into an empty directory. From that directory, check the four hashes, the disk images and both extracted apps.

```sh
(
    set -e
    shasum -a 256 -c SHA256SUMS.txt
    for target in Intel AppleSilicon; do
        expected=x86_64
        if [ "$target" = AppleSilicon ]; then expected=arm64; fi
        hdiutil verify "Paint4Mac-$target.dmg"
        codesign --verify --strict "Paint4Mac-$target.dmg"
        mkdir -p "extracted/$target"
        ditto -x -k "Paint4Mac-$target.zip" "extracted/$target"
        app="extracted/$target/Paint4Mac.app"
        codesign --verify --deep --strict "$app"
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

Paint4Mac uses no restricted entitlements and needs no provisioning profile. [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution) is a separate step. This workflow does not submit the app to Apple’s notary service.

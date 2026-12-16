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
3. Run `Scripts/release-notes.py v0.1.1` with the intended tag, then commit the version and changelog together. Push to main and check [the Mac build](https://github.com/tidus4400/Paint4Mac/actions/workflows/checks.yml).
4. Tag the tested commit. Substitute the next version each time. Published versions keep their original tags and assets.

```sh
git tag -a v0.1.1 -m "Paint4Mac 0.1.1"
git push origin refs/tags/v0.1.1
```

## Wait for CodeQL

GitHub's default CodeQL setup scans pushes to main. The [release workflow](../.github/workflows/checks.yml) checks the scan on both main pushes and release tags. [The gate](../Scripts/codeql_gate.py) matches the full commit SHA, repository, branch and GitHub-managed workflow path using the [workflow runs API](https://docs.github.com/en/rest/actions/workflow-runs). A newer commit on main cannot satisfy a tag's check.

The latest matching run and its [analysis jobs](https://docs.github.com/en/rest/actions/workflow-jobs) must complete successfully, including Actions, Python and Swift. The workflow waits up to an hour for a missing or pending scan. Failure, cancellation, skipped languages or an incomplete response block signing. The signed-package jobs check again before publication in case a new scan started during approval or signing.

Open **Require CodeQL on the exact commit** in Actions for the scan link and elapsed time per active step. Swift's [Autobuild](https://docs.github.com/en/code-security/how-tos/find-and-fix-code-vulnerabilities/manage-your-configuration/codeql-for-compiled-languages) can run quietly for several minutes before SwiftPM prints its first line. Check the step and job status before canceling.

If blocked, resolve the cause. If GitHub allows a full re-run for the same commit, wait for it to pass and retry the blocked release jobs. GitHub can reject direct retries of managed scans. In that case, a new push to main starts a fresh scan for the new commit. Only tag a commit that passed, and never move a published tag. Keep the required language list and tests in sync with the repository's CodeQL configuration.

## Review and publish

The tag workflow checks that the commit is on main and the tag matches the app and changelog. Each architecture runs the [complete suite](Testing.md) on its own Mac, builds with `Scripts/build.sh` and exercises the extracted archive through Launch Services. Successful pushes to main also keep development artifacts in Actions for 30 days.

Review the tag, source changes and workflow before approving **macos-signing** in the Actions run. Only the signing job uses that environment. For each architecture it signs the embedded Swift runtime, app and disk image with Developer ID and a secure timestamp. The signing keychain is temporary. Two fresh native Macs with read-only repository access verify the signed artifacts, compare the app in each DMG and ZIP, and run the external-open regression against each signed app. Publication requires both jobs to pass. The final job verifies checksums and the tag again before creating the release with the matching changelog entry. Only that job can write releases. Inspect a failed run and retry it after fixing the cause. Never move a published tag.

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

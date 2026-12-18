#!/bin/bash
# Runs only on a fresh GitHub-hosted Mac in the protected signing environment.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
: "${BUILD_CERTIFICATE_BASE64:?Missing protected signing certificate}"
: "${P12_PASSWORD:?Missing certificate password}"
: "${APPLE_API_KEY_BASE64:?Missing App Store Connect private key}"
: "${APPLE_API_KEY_ID:?Missing App Store Connect key ID}"
: "${APPLE_API_ISSUER_ID:?Missing App Store Connect issuer ID}"
: "${RUNNER_TEMP:?Run from the release workflow}"
work=$(mktemp -d "$RUNNER_TEMP/paint-signing.XXXXXXXX")
keychain="$work/release.keychain-db"
cleanup() {
    security delete-keychain "$keychain" >/dev/null 2>&1 || true
    rm -rf "$work"
}
trap cleanup EXIT
printf '%s' "$APPLE_API_KEY_BASE64" | /usr/bin/base64 -D > "$work/AuthKey.p8"
auth=(--key "$work/AuthKey.p8" --key-id "$APPLE_API_KEY_ID" --issuer "$APPLE_API_ISSUER_ID")
unset APPLE_API_KEY_BASE64 APPLE_API_KEY_ID APPLE_API_ISSUER_ID
password=$(openssl rand -hex 32)
printf '%s' "$BUILD_CERTIFICATE_BASE64" | /usr/bin/base64 -D > "$work/identity.p12"
unset BUILD_CERTIFICATE_BASE64
security create-keychain -p "$password" "$keychain"
security set-keychain-settings -lut 900 "$keychain"
security unlock-keychain -p "$password" "$keychain"
security import "$work/identity.p12" -k "$keychain" -P "$P12_PASSWORD" -f pkcs12 -T /usr/bin/codesign
unset P12_PASSWORD
rm -f "$work/identity.p12"
security set-key-partition-list -S apple-tool:,apple: -k "$password" "$keychain" >/dev/null
umask 022
security list-keychains -d user -s "$keychain"
identity=$(security find-identity -v -p codesigning "$keychain" | awk '/"Developer ID Application:/ {print $2}')
[[ "$identity" =~ ^[0-9A-Fa-f]{40}$ ]] || { echo "Expected exactly one valid Developer ID Application identity." >&2; exit 1; }

# Unlock only for signing. Apple may take longer than the keychain idle timeout.
sign() {
    security unlock-keychain -p "$password" "$keychain"
    codesign --force --timestamp --keychain "$keychain" --sign "$identity" "$@"
    security lock-keychain "$keychain"
}

notarize() {
    local archive=$1 product=$2 submission status
    echo "Submitting ${archive##*/} for notarization"
    xcrun notarytool submit "$archive" "${auth[@]}" --output-format json > "$work/submission.json"
    submission=$(plutil -extract id raw -expect string -o - "$work/submission.json")
    [[ -n "$submission" ]] || return 1
    echo "Waiting for Apple submission $submission"
    if ! xcrun notarytool wait "$submission" "${auth[@]}" --timeout 60m --output-format json > "$work/result.json" ||
       ! status=$(plutil -extract status raw -expect string -o - "$work/result.json") ||
       [[ "$status" != Accepted ]]; then
        echo "Acceptance unconfirmed for ${archive##*/} (submission $submission)." >&2
        xcrun notarytool log "$submission" "${auth[@]}" >&2 || echo "No submission log available yet." >&2
        return 1
    fi
    echo "Apple accepted ${archive##*/} ($submission)"
    xcrun stapler staple "$product"
    xcrun stapler validate "$product"
}

mkdir -p dist
packages=()
for target in Intel AppleSilicon; do
    app="build/$target/Paint4Mac.app"
    base="Paint4Mac-$target"
    volume="$work/$target"
    sign --options runtime "$app/Contents/Frameworks/libswift_Concurrency.dylib"
    sign --options runtime "$app"
    Scripts/verify-app.sh "$app" "$target" --distribution

    # ZIPs cannot carry tickets. Staple the app before creating either download.
    ditto -c -k --sequesterRsrc --keepParent "$app" "$work/$base.zip"
    notarize "$work/$base.zip" "$app"

    mkdir -p "$volume"
    ditto "$app" "$volume/Paint4Mac.app"
    ln -s /Applications "$volume/Applications"
    hdiutil create -quiet -volname "$base" -srcfolder "$volume" -format UDZO -fs HFS+ "dist/$base.dmg"
    sign "dist/$base.dmg"
    notarize "dist/$base.dmg" "dist/$base.dmg"
    codesign --verify --strict "dist/$base.dmg"
    hdiutil verify "dist/$base.dmg"

    ditto -c -k --sequesterRsrc --keepParent "$app" "dist/$base.zip"
    ditto -x -k "dist/$base.zip" "$work/verify/$target"
    Scripts/verify-app.sh "$work/verify/$target/Paint4Mac.app" "$target" --distribution
    packages+=("$base.dmg" "$base.zip")
done
(cd dist && shasum -a 256 "${packages[@]}" > SHA256SUMS.txt)

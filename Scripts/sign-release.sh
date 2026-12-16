#!/bin/bash
# Runs only on a fresh GitHub-hosted Mac in the protected signing environment.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
: "${BUILD_CERTIFICATE_BASE64:?Missing protected signing certificate}"
: "${P12_PASSWORD:?Missing certificate password}"
: "${RUNNER_TEMP:?Run from the release workflow}"
work=$(mktemp -d "$RUNNER_TEMP/paint-signing.XXXXXXXX")
keychain="$work/release.keychain-db"
cleanup() {
    security delete-keychain "$keychain" >/dev/null 2>&1 || true
    rm -rf "$work"
}
trap cleanup EXIT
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
unset password
umask 022
security list-keychains -d user -s "$keychain"
identity=$(security find-identity -v -p codesigning "$keychain" | awk '/"Developer ID Application:/ {print $2}')
[[ "$identity" =~ ^[0-9A-Fa-f]{40}$ ]] || { echo "Expected exactly one valid Developer ID Application identity." >&2; exit 1; }

sign=(codesign --force --timestamp --keychain "$keychain" --sign "$identity")
mkdir -p dist
packages=()
for target in Intel AppleSilicon; do
    app="build/$target/Paint4Mac.app"
    base="Paint4Mac-$target"
    volume="$work/$target"
    "${sign[@]}" --options runtime "$app/Contents/Frameworks/libswift_Concurrency.dylib"
    "${sign[@]}" --options runtime "$app"
    Scripts/verify-app.sh "$app" "$target" --distribution

    mkdir -p "$volume"
    ditto "$app" "$volume/Paint4Mac.app"
    ln -s /Applications "$volume/Applications"
    hdiutil create -quiet -volname "$base" -srcfolder "$volume" -format UDZO -fs HFS+ "dist/$base.dmg"
    "${sign[@]}" "dist/$base.dmg"
    codesign --verify --strict "dist/$base.dmg"
    hdiutil verify "dist/$base.dmg"

    ditto -c -k --sequesterRsrc --keepParent "$app" "dist/$base.zip"
    ditto -x -k "dist/$base.zip" "$work/verify/$target"
    Scripts/verify-app.sh "$work/verify/$target/Paint4Mac.app" "$target" --distribution
    packages+=("$base.dmg" "$base.zip")
done
(cd dist && shasum -a 256 "${packages[@]}" > SHA256SUMS.txt)

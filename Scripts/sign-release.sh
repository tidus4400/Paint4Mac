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

app=build/Paint4Mac.app
sign=(codesign --force --timestamp --keychain "$keychain" --sign "$identity")
"${sign[@]}" --options runtime "$app/Contents/Frameworks/libswift_Concurrency.dylib"
"${sign[@]}" --options runtime "$app"
Scripts/verify-app.sh "$app" --distribution

mkdir -p dist "$work/volume"
ditto "$app" "$work/volume/Paint4Mac.app"
ln -s /Applications "$work/volume/Applications"
hdiutil create -quiet -volname Paint4Mac -srcfolder "$work/volume" -format UDZO -fs HFS+ dist/Paint4Mac.dmg
"${sign[@]}" dist/Paint4Mac.dmg
codesign --verify --strict dist/Paint4Mac.dmg
hdiutil verify dist/Paint4Mac.dmg
ditto -c -k --sequesterRsrc --keepParent "$app" dist/Paint4Mac.zip
ditto -x -k dist/Paint4Mac.zip "$work/verify"
Scripts/verify-app.sh "$work/verify/Paint4Mac.app" --distribution
(cd dist && shasum -a 256 Paint4Mac.dmg Paint4Mac.zip > SHA256SUMS.txt)

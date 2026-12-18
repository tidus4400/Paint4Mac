#!/bin/bash
# This launches Paint4Mac. Run only on a disposable Mac with a desktop session.
set -euo pipefail
target=${1:?Supply Intel or AppleSilicon}
dir=${2:?Supply the package directory}
case "$target" in
    Intel) arch=x86_64 ;;
    AppleSilicon) arch=arm64 ;;
    *) exit 2 ;;
esac
[[ $(uname -m) == "$arch" ]] || { echo "Run on a native $arch machine" >&2; exit 1; }
stage=$(mktemp -d "${TMPDIR:-/tmp}/Paint4Mac.XXXXXXXX")
mounted=false
cleanup() {
    if $mounted; then hdiutil detach "$stage/disk" -quiet || return 1; fi
    rm -rf "$stage"
}
trap cleanup EXIT
app="$stage/unpacked/Paint4Mac.app"
base="$dir/Paint4Mac-$target"
if [[ $# == 2 ]]; then
    ditto -x -k "$base-development.zip" "$stage/unpacked"
    Scripts/verify-app.sh "$app" "$target"
elif [[ $# == 3 && $3 == --distribution ]]; then
    (cd "$dir" && shasum -a 256 -c SHA256SUMS.txt)
    ditto -x -k "$base.zip" "$stage/unpacked"
    Scripts/verify-app.sh "$app" "$target" --distribution
    xcrun stapler validate "$app"
    spctl --assess --type execute --verbose=4 "$app"
    if command -v syspolicy_check >/dev/null; then
        syspolicy_check distribution "$app"
    fi
    codesign --verify --strict "$base.dmg"
    hdiutil verify "$base.dmg"
    xcrun stapler validate "$base.dmg"
    spctl --assess --type open --context context:primary-signature --verbose=4 "$base.dmg"
    hdiutil attach -nobrowse -readonly -noautoopen -mountpoint "$stage/disk" "$base.dmg"
    mounted=true
    Scripts/verify-app.sh "$stage/disk/Paint4Mac.app" "$target" --distribution
    diff -qr "$app" "$stage/disk/Paint4Mac.app"
    # stapler requires a writable parent directory, even for validation.
    ditto "$stage/disk/Paint4Mac.app" "$stage/Paint4Mac.app"
    xcrun stapler validate "$stage/Paint4Mac.app"
    test "$(readlink "$stage/disk/Applications")" = /Applications
    hdiutil detach "$stage/disk" -quiet
    mounted=false
else
    exit 2
fi
cmp LICENSE "$app/Contents/Resources/LICENSE.txt"
cmp Resources/Info.plist "$app/Contents/Info.plist"
test -s "$app/Contents/Resources/Paint4Mac.icns"
xcrun swiftc Tests/Integration/FinderOpen.swift -o "$stage/FinderOpen"
"$stage/FinderOpen" "$app"

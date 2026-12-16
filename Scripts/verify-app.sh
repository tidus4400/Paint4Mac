#!/bin/bash
set -euo pipefail

app="${1:?Supply a path to Paint4Mac.app}"
case "${2:-}" in
    Intel) arch=x86_64 ;;
    AppleSilicon) arch=arm64 ;;
    *) echo "Choose Intel or AppleSilicon as the second argument." >&2; exit 2 ;;
esac
[[ $# == 2 || ( $# == 3 && "$3" == --distribution ) ]] || exit 2

plist="$app/Contents/Info.plist"
for key in CFBundleShortVersionString CFBundleVersion; do
    actual=$(plutil -extract "$key" raw "$plist")
    expected=$(plutil -extract "$key" raw Resources/Info.plist)
    [[ "$actual" == "$expected" ]] || { echo "Expected $key $expected, found $actual" >&2; exit 1; }
done
library="$app/Contents/Frameworks/libswift_Concurrency.dylib"
for file in "$app/Contents/MacOS/Paint4Mac" "$library"; do
    test -x "$file"
    actual=$(xcrun lipo -archs "$file")
    if [[ "$actual" != "$arch" ]]; then
        echo "Expected only $arch in $file, found $actual" >&2
        exit 1
    fi
done
codesign --verify --deep --strict "$app"
if [[ "${3:-}" == "--distribution" ]]; then
    for file in "$app" "$library"; do
        details=$(codesign --display --verbose=4 "$file" 2>&1)
        grep -q '^Authority=Developer ID Application:' <<< "$details"
        grep -q '^Timestamp=' <<< "$details"
        grep -q 'flags=.*runtime' <<< "$details"
    done
fi
echo "Verified Paint4Mac for $2 ($arch only)."

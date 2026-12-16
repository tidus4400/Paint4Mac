#!/bin/bash
set -euo pipefail

app="${1:?Supply a path to Paint4Mac.app}"
plist="$app/Contents/Info.plist"
version=$(plutil -extract CFBundleShortVersionString raw "$plist")
expected=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
[[ "$version" == "$expected" ]] || { echo "Expected $expected, found $version" >&2; exit 1; }
for file in "$app/Contents/MacOS/Paint4Mac" "$app/Contents/Frameworks/libswift_Concurrency.dylib"; do
    test -x "$file"
    arches=" $(xcrun lipo -archs "$file") "
    [[ "$arches" == *" arm64 "* && "$arches" == *" x86_64 "* ]] || exit 1
done
codesign --verify --all-architectures --deep --strict "$app"
if [[ "${2:-}" == "--distribution" ]]; then
    for file in "$app" "$app/Contents/Frameworks/libswift_Concurrency.dylib"; do
        details=$(codesign --display --verbose=4 "$file" 2>&1)
        grep -q '^Authority=Developer ID Application:' <<< "$details"
        grep -q '^Timestamp=' <<< "$details"
        grep -q 'flags=.*runtime' <<< "$details"
    done
fi
echo "Verified Paint4Mac $version for Intel and Apple Silicon."

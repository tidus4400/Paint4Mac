#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest="$PWD/build/Paint4Mac.app"
mkdir -p "$dest/Contents/MacOS" "$dest/Contents/Resources"
cp Resources/Info.plist "$dest/Contents/Info.plist"
for arch in arm64 x86_64; do
    out="$PWD/.build/universal/$arch"
    mkdir -p "$out"
    flags=(-swift-version 5 -target "$arch-apple-macosx11.0" -O -whole-module-optimization -parse-as-library)
    xcrun swiftc "${flags[@]}" -module-name PaintCore -emit-module -emit-module-path "$out/PaintCore.swiftmodule" \
        -emit-object Sources/PaintCore/*.swift -o "$out/PaintCore.o"
    xcrun swiftc "${flags[@]}" -module-name Paint4Mac -I "$out" "$out/PaintCore.o" \
        Sources/Paint4Mac/*.swift -o "$out/Paint4Mac"
done
xcrun lipo -create .build/universal/{arm64,x86_64}/Paint4Mac -output "$dest/Contents/MacOS/Paint4Mac"
arches="$(xcrun lipo -archs "$dest/Contents/MacOS/Paint4Mac")"
[[ "$arches" == *arm64* && "$arches" == *x86_64* ]] || exit 1
codesign --force --sign - "$dest"
codesign --verify --strict "$dest"
echo "$dest"

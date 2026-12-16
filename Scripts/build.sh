#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest="$PWD/build/Paint4Mac.app"
mkdir -p "$dest/Contents/MacOS" "$dest/Contents/Resources" "$dest/Contents/Frameworks"
cp Resources/Info.plist "$dest/Contents/Info.plist"
cp LICENSE "$dest/Contents/Resources/LICENSE.txt"
Scripts/icon.sh
for arch in arm64 x86_64; do
    out="$PWD/.build/universal/$arch"
    mkdir -p "$out"
    flags=(-swift-version 5 -target "$arch-apple-macosx11.0" -O -whole-module-optimization -parse-as-library)
    xcrun swiftc "${flags[@]}" -module-name PaintCore -emit-module -emit-module-path "$out/PaintCore.swiftmodule" \
        -emit-object Sources/PaintCore/*.swift -o "$out/PaintCore.o"
    xcrun swiftc "${flags[@]}" -module-name Paint4Mac -I "$out" "$out/PaintCore.o" \
        -Xlinker -rpath -Xlinker @executable_path/../Frameworks Sources/Paint4Mac/*.swift -o "$out/Paint4Mac"
done
xcrun lipo -create .build/universal/{arm64,x86_64}/Paint4Mac -output "$dest/Contents/MacOS/Paint4Mac"
arches="$(xcrun lipo -archs "$dest/Contents/MacOS/Paint4Mac")"
[[ "$arches" == *arm64* && "$arches" == *x86_64* ]] || exit 1
# Big Sur predates the Swift concurrency runtime installed by later macOS versions.
runtime="$(dirname "$(xcrun --find swiftc)")/../lib/swift-5.5/macosx"
cp "$runtime/libswift_Concurrency.dylib" "$dest/Contents/Frameworks/"
codesign --force --sign - "$dest/Contents/Frameworks/libswift_Concurrency.dylib"
codesign --force --sign - "$dest"
codesign --verify --deep --strict "$dest"
echo "$dest"

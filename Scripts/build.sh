#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

targets=(Intel AppleSilicon)
if [[ $# -gt 0 ]]; then
    if [[ $# != 1 || ( "$1" != Intel && "$1" != AppleSilicon ) ]]; then
        echo "Usage: Scripts/build.sh [Intel|AppleSilicon]" >&2
        exit 2
    fi
    targets=("$1")
fi

Scripts/icon.sh
# Big Sur needs the back-deployed Swift runtime. Ship only the matching slice.
runtime="$(dirname "$(xcrun --find swiftc)")/../lib/swift-5.5/macosx/libswift_Concurrency.dylib"
for target in "${targets[@]}"; do
    case "$target" in
        Intel) arch=x86_64 ;;
        AppleSilicon) arch=arm64 ;;
    esac
    out="$PWD/.build/native/$arch"
    dest="$PWD/build/$target/Paint4Mac.app"
    mkdir -p "$out" "$dest/Contents/MacOS" "$dest/Contents/Resources" "$dest/Contents/Frameworks"
    cp Resources/Info.plist "$dest/Contents/Info.plist"
    cp LICENSE "$dest/Contents/Resources/LICENSE.txt"
    cp .build/Paint4Mac.icns "$dest/Contents/Resources/"

    flags=(-swift-version 5 -target "$arch-apple-macosx11.0" -O -whole-module-optimization -parse-as-library)
    xcrun swiftc "${flags[@]}" -module-name PaintCore -emit-module -emit-module-path "$out/PaintCore.swiftmodule" \
        -emit-object Sources/PaintCore/*.swift -o "$out/PaintCore.o"
    xcrun swiftc "${flags[@]}" -module-name Paint4Mac -I "$out" "$out/PaintCore.o" \
        -Xlinker -rpath -Xlinker @executable_path/../Frameworks Sources/Paint4Mac/*.swift \
        -o "$dest/Contents/MacOS/Paint4Mac"

    library="$dest/Contents/Frameworks/libswift_Concurrency.dylib"
    xcrun lipo "$runtime" -thin "$arch" -output "$library"
    chmod +x "$library"
    codesign --force --sign - "$library"
    codesign --force --sign - "$dest"
    Scripts/verify-app.sh "$dest" "$target"
    echo "$dest"
done

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
icons=.build/Paint4Mac.iconset
mkdir -p "$icons"
sips -s format png Resources/Paint4Mac.svg --out .build/icon.png >/dev/null
for size in 16 32 128 256 512; do
    sips -Z "$size" .build/icon.png --out "$icons/icon_${size}x${size}.png" >/dev/null
    sips -Z "$((size*2))" .build/icon.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o build/Paint4Mac.app/Contents/Resources/Paint4Mac.icns

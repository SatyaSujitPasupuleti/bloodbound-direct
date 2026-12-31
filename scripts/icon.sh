#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
bash scripts/build.sh icon
(cd .build && ./BloodIcon)
mkdir -p .build/Bloodbound.iconset
clang -framework AppKit scripts/icon.m -o .build/icon
.build/icon
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" .build/icon.png --out ".build/Bloodbound.iconset/icon_${size}x${size}.png" >/dev/null
    double=$((2*size))
    sips -z "$double" "$double" .build/icon.png --out ".build/Bloodbound.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns .build/Bloodbound.iconset -o .build/Bloodbound.icns

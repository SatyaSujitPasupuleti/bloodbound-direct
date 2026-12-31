#!/bin/bash
# Apple Clang 16 cannot compile #embed. Work only on the frozen IR export,
# never on files in Blood's verified package cache.
set -euo pipefail
cd "$1"
grep -Fxq 'target: aarch64-apple-darwin' MANIFEST.txt
ui=native/p0001
(cd "$ui/mac"
    for header in shaders_msl.h shaders_metallib.inc; do
        while IFS= read -r line || [ -n "$line" ]; do
            case "$line" in
                '#embed '*)
                    file=$(printf '%s' "$line" | cut -d '"' -f2)
                    case "$file" in
                        ui_types.metal.inc|shaders.metal.inc|shaders.metallib) ;;
                        *) echo "Unexpected embedded file" >&2; exit 1 ;;
                    esac
                    od -An -v -tu1 "$file" | awk '{for(i=1;i<=NF;i++)printf "%s,",$i; print ""}'
                    ;;
                *) printf '%s\n' "$line" ;;
            esac
        done < "$header" > "$header.tmp"
        mv "$header.tmp" "$header"
    done
)
mkdir obj
printf '%s\n' *.ll | xargs -P 4 -I{} clang -mmacosx-version-min=15.0 -O0 -Wno-override-module -c {} -o obj/{}.o
clang -mmacosx-version-min=15.0 -Wl,-dead_strip -std=c2x -fobjc-arc -o "$2" obj/*.o "$3" \
    native/p0000/bridge.c native/p0000/*.m "$ui/linux/wayland_stubs.c" "$ui"/mac/*.m \
    -lcurl -framework AppKit -framework WebKit -framework Security -framework Metal \
    -framework QuartzCore -framework CoreText -framework CoreGraphics -framework ImageIO \
    -framework UniformTypeIdentifiers -framework Carbon -framework CoreVideo -framework IOSurface

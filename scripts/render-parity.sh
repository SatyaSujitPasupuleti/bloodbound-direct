#!/bin/bash
set -euo pipefail
cd "$1"
mkdir frames
export BLOODBOUND_TEST=1
if [[ $1 == linux ]]; then
    HOME=$(mktemp -d)
    export HOME XDG_RUNTIME_DIR="$HOME" XDG_CACHE_HOME="$HOME"
fi
failed=0
for width in 890 1140; do
    pages="0 1 2 3 4 5 6 7 8 10 11 12 15 16 17 18 19 55 56 57 58 60 61"
    if [[ $width == 890 ]]; then pages="$pages 14"; fi
    for page in $pages; do
        echo "Rendering $width page $page"
        name="frames/$width-$page"
        if ! BLOODBOUND_PAGE=$page "./$width" --headless-render "$name.png" --frames 3 >"$name.log" 2>&1 || ! test -s "$name.png"; then
            failed=1
        fi
        tail -6 "$name.log"
    done
done
exit "$failed"

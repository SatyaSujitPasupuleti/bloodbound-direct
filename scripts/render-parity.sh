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
    for page in 0 1 2 3 4 5 6 7 8 16 55 56 57 58 60 61; do
        echo "Rendering $width page $page"
        name="frames/$width-$page"
        if ! BLOODBOUND_PAGE=$page "./$width" --headless-render "$name.png" --frames 3 >"$name.log" 2>&1 || ! test -s "$name.png"; then
            failed=1
        fi
        tail -6 "$name.log"
    done
done
exit "$failed"

#!/bin/bash
set -euo pipefail
echo "Experimental Linux build"
cd "$(dirname "$0")/run"
export HOME="$(mktemp -d)"
export XDG_CACHE_HOME="$HOME" XDG_RUNTIME_DIR="$HOME"
echo "Isolated profile and renders in $HOME"
BLOODBOUND_PROFILE_TEST=1 ./BloodProfile
for binary in BloodRoom BloodCheck; do
    BLOODBOUND_TEST=1 "./$binary" --headless-render "$HOME/$binary.png" --frames 3
    test -s "$HOME/$binary.png"
done
if [ "${1:-}" = "--online" ]; then
    BLOODBOUND_WARM=0 ./BloodPrefetch
    BLOODBOUND_WARM=1 ./BloodPrefetch
fi
echo "All requested tests passed"

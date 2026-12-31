#!/bin/sh
# Explicit, opt-in public network check. Never use the normal library profile.
set -eu
cd "$(dirname "$0")/.."
bash scripts/build.sh transfer
cd .build
temp=$(mktemp -d)
folder="$temp/Book Tests"
mkdir "$folder"
printf original > "$folder/Pride and Prejudice.epub"
HOME="$temp" LOCALAPPDATA="$temp" BLOODBOUND_PROFILE_TEST=1 ./BloodTransfer
test "$(cat "$folder/Pride and Prejudice.epub")" = original
unzip -tq "$folder/Pride and Prejudice (2).epub"
test "$(find "$folder" -type f | wc -l)" -eq 2

#!/bin/bash
# Compile the full Blood app for both desktop ABIs without a target linker.
set -eu
cd "$(dirname "$0")/.."
root="$PWD/.build"
tree="$root/blood-0.0.25"
if [ ! -f "$tree/LICENSE" ]; then echo "Run scripts/setup.sh first." >&2; exit 1; fi
. scripts/packages.sh
workspace=$(mktemp -d "$root/targets.XXXXXX")
mkdir "$workspace/src"
cp src/* "$workspace/src/"
bash scripts/adapter.sh "$workspace/src"
cp workspace.blood package.lock "$workspace/"
cd "$workspace"
export BLOOD_CACHE_DIR="${BLOOD_CACHE_DIR:-$(mktemp -d)}"
for target in x86_64-unknown-linux-gnu x86_64-pc-windows-msvc; do
    "${BLOOD:-blood}" --frozen build room.main --target "$target" --emit ir -o "$target.ll"
    test -s "$target.ll/MANIFEST.txt"
    grep -Fq "target triple = \"$target\"" "$target.ll/"*-entry.ll
done

#!/bin/bash
# A missing package or changed hash must never silently resolve during a build.
set -euo pipefail
cd "$(dirname "$0")/.."
. scripts/packages.sh
blood=${BLOOD:-blood}
export BLOOD_OFFLINE=1
"$blood" pkg fetch --offline --frozen
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
mkdir "$temp/src"
cp workspace.blood package.lock "$temp/"
cp src/package.blood "$temp/src/"
cd "$temp"
if BLOOD_PKG_CACHE="$temp/empty" "$blood" pkg fetch --offline --frozen > missing.log 2>&1; then
    echo "Accepted an empty package cache" >&2
    exit 1
fi
sed 's/blake3:[0-9a-f]*/blake3:0000000000000000000000000000000000000000000000000000000000000000/' package.lock > changed
cp changed package.lock
if "$blood" pkg fetch --offline --frozen > changed.log 2>&1; then
    echo "Accepted changed package hashes" >&2
    exit 1
fi
cmp changed package.lock
echo "Frozen package cache and checksum controls passed"

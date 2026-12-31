#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
mkdir -p "$temp/scripts" "$temp/.build/data" "$temp/output"
cp scripts/package-resources.sh "$temp/scripts/"
ln -s "$PWD/resources" "$temp/resources"
cd "$temp"
printf unrelated > .build/data/private-8
printf stale > .build/data/0-9
bash scripts/package-resources.sh output
test ! -e output/data/private-8
test "$(find output/data -type f | wc -l)" -eq 2
test ! -e output/data/0-9
echo "Verified catalog-only package without private artwork"

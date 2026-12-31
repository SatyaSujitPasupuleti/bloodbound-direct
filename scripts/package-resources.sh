#!/bin/bash
# Package exact source files. The renderer generates the entire room offline.
set -eu
out=${1:?expected a fresh package resource directory}
case "$out" in /*) ;; *) out="$PWD/$out" ;; esac
cd "$(dirname "$0")/.."
mkdir "$out/data"
cp resources/catalog.json resources/catalog.tsv "$out/data/"

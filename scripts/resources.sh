#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build/data
cp resources/catalog.tsv resources/catalog.json .build/data/

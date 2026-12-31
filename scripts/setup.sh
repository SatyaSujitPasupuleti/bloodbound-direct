#!/bin/bash
# Supply the pinned upstream source tarball locally. No network on build.
set -euo pipefail
archive=${1:-.build/upstream.tgz}
case "$archive" in /*) ;; *) archive="$PWD/$archive" ;; esac
cd "$(dirname "$0")/.."
mkdir -p .build
digest=26bbe6ab2fc277aca02817b9020e592d89e1af0b32552dfbc6a0aa7e460205ca
if [ ! -f "$archive" ] || [ "$(shasum -a 256 "$archive" | cut -d' ' -f1)" != "$digest" ]; then
    echo "Supply the Blood 0.0.25 source archive with SHA-256 $digest" >&2
    exit 1
fi
tree=blood-0.0.25
tar xzf "$archive" -C .build "$tree/pkg/image/fixtures/jpeg/baseline.jpg" "$tree/LICENSE" "$tree/THIRD-PARTY-NOTICES.md" "$tree/UNICODE-LICENSE.txt"

. scripts/packages.sh
# Resolve in a disposable workspace so setup cannot modify the reviewed lock.
stage=$(mktemp -d "$PWD/.build/setup.XXXXXX")
trap 'rm -rf "$stage"' EXIT
mkdir "$stage/src"
cp workspace.blood package.lock "$stage/"
cp src/package.blood "$stage/src/"
(
    cd "$stage"
    "${BLOOD:-blood}" pkg fetch
    cmp package.lock ../../package.lock
    "${BLOOD:-blood}" pkg fetch --offline --frozen
)

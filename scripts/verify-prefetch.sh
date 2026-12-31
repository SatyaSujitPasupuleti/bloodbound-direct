#!/bin/bash
# Opt-in network check. Only two public catalog cover IDs leave this process.
set -eu
cd "$(dirname "$0")/.."
bash scripts/build.sh prefetch
cd .build
temp=$(mktemp -d)
mkdir -p "$temp/Library/Caches"
case "$(uname)" in MINGW*|MSYS*|CYGWIN*) temp=$(cygpath -am "$temp") ;; esac
export HOME="$temp" XDG_CACHE_HOME="$temp" LOCALAPPDATA="$temp"
echo "Cold start, one visible cover and one prefetch"
time BLOODBOUND_WARM=0 ./BloodPrefetch
echo "New process, both covers from disk"
time BLOODBOUND_WARM=1 ./BloodPrefetch
echo "Passed with zero repeat transfers"

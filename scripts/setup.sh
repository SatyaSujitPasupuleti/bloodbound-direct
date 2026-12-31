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
tar xzf "$archive" -C .build "$tree/pkg" "$tree/std" "$tree/LICENSE" "$tree/THIRD-PARTY-NOTICES.md" "$tree/UNICODE-LICENSE.txt"
# Apple Clang versions without C23 #embed need literal byte lists.
if [ "$(uname)" = Darwin ]; then
    cd ".build/$tree/pkg/ui/mac"
    for header in shaders_msl.h shaders_metallib.inc; do
        while IFS= read -r line || [ -n "$line" ]; do
            case "$line" in
                '#embed '*)
                    file=$(printf '%s' "$line" | cut -d '"' -f2)
                    od -An -v -tu1 "$file" | awk '{for(i=1;i<=NF;i++)printf "%s,",$i; print ""}'
                    ;;
                *) printf '%s\n' "$line" ;;
            esac
        done < "$header" > "$header.tmp"
        mv "$header.tmp" "$header"
    done
fi

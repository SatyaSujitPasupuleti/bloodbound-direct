#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
temp=$(mktemp -d)
# Run every provider's existing v1 contract test in isolation too.
if [ -n "${BLOODBOUND_ADAPTERS:-}" ]; then
    IFS=: read -r -a adapters <<< "$BLOODBOUND_ADAPTERS"
    for dir in "${adapters[@]}"; do
        (
            unset BLOODBOUND_ADAPTERS
            export BLOODBOUND_ADAPTER="$dir"
            bash scripts/build.sh profile
            cd .build
            home=$(mktemp -d)
            HOME="$home" LOCALAPPDATA="$home" BLOODBOUND_PROFILE_TEST=1 ./BloodProfile
            if [ "$(uname)" = Darwin ]; then
                clang -I"$dir" -I../src "$dir/tests/test-account.c" -lcurl -o BloodAccountTest
                ./BloodAccountTest
            fi
        )
    done
fi
# These temporary adapters contain no transport or credential code.
for n in 1 2; do
    dir="$temp/$n"
    mkdir -p "$dir/tests"
    echo bloodbound-account-v1 > "$dir/interface.txt"
    echo 'namespace room' > "$dir/editions.blood"
    touch "$dir/account.m" "$dir/account_platform.h"
    sed "s/NUMBER/$n/g" tests/registry/adapter.blood > "$dir/adapter.blood"
    sed "s/NUMBER/$n/g" tests/registry/mock-account.h > "$dir/account.h"
    cp "$dir/account.h" "$dir/tests/mock-account.h"
done
unset BLOODBOUND_ADAPTER
mkdir "$temp/check"
if BLOODBOUND_ADAPTERS="$temp/1:$temp/1" bash scripts/adapter.sh "$temp/check" 2>"$temp/error"; then exit 1; fi
grep -q 'Duplicate adapter ID' "$temp/error"
export BLOODBOUND_ADAPTERS="$temp/1:$temp/2"
bash scripts/build.sh profile
cd .build
home=$(mktemp -d)
HOME="$home" LOCALAPPDATA="$home" BLOODBOUND_PROFILE_TEST=1 BLOODBOUND_REGISTRY_TEST=1 ./BloodProfile
echo "Provider isolation, routing, restart and removal passed"

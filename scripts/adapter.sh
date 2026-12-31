#!/bin/bash
# Generate the binding table from explicitly reviewed local directories only.
set -eu
dest=$1
target=${2:-}
if [ -n "${BLOODBOUND_ADAPTERS:-}" ] && [ -n "${BLOODBOUND_ADAPTER:-}" ]; then
    echo "Select BLOODBOUND_ADAPTERS or BLOODBOUND_ADAPTER, not both" >&2
    exit 1
fi
paths=${BLOODBOUND_ADAPTERS:-${BLOODBOUND_ADAPTER:-}}
[ -n "$paths" ] || exit 0
case "$paths" in :*|*:|*::*|*$'\n'*) echo "Invalid adapter path list" >&2; exit 1 ;; esac
IFS=: read -r -a adapters <<< "$paths"
count=${#adapters[@]}
blood="$dest/adapter.blood"
native="$dest/account.h"
mac="$dest/account.m"
printf 'namespace room\nfn adapter_count() -> u64 { %su64 }\n' "$count" > "$blood"
echo 'static uint64_t selected_adapter;' > "$native"
: > "$mac"
ids=()
for i in "${!adapters[@]}"; do
    dir=${adapters[i]}
    case "$dir" in /*) ;; *) echo "Expected an absolute adapter path" >&2; exit 1 ;; esac
    for file in interface.txt adapter.blood editions.blood account.h; do
        if [ ! -f "$dir/$file" ] || [ -L "$dir/$file" ]; then
            echo "Missing or linked adapter file: $file" >&2
            exit 1
        fi
    done
    if [ "$(cat "$dir/interface.txt")" != "bloodbound-account-v1" ]; then
        echo "Incompatible account adapter" >&2
        exit 1
    fi
    # Fail before compilation if two adapters claim the same storage identity.
    id=$(sed -nE 's/^[[:space:]]*fn adapter_id\(\)[^{]*\{[[:space:]]*"([a-zA-Z0-9-]+)"[[:space:]]*\}.*/\1/p' "$dir/adapter.blood" | tr '[:upper:]' '[:lower:]')
    case "$id" in
        ''|profile|adapter|downloads|source|repo|kindle|*$'\n'*) echo "Expected a stable, literal adapter ID" >&2; exit 1 ;;
    esac
    if [ "${#id}" -gt 64 ]; then echo "Adapter ID too long" >&2; exit 1; fi
    for prior in "${ids[@]:-}"; do
        if [ "$prior" = "$id" ]; then echo "Duplicate adapter ID" >&2; exit 1; fi
    done
    ids+=("$id")
    # Qualify the public v1 hooks. Adapter-private names use a provider prefix.
    for unit in adapter editions; do
        sed -E -e 's/needs \{ LibraryHost \}/needs { LibraryHost, std.sys.Fs }/g' -e "s/(^|[^a-zA-Z0-9_])adapter_(id|name|host|action|poll)([[:space:]]*\\()/\\1slot${i}_\\2\\3/g" \
            "$dir/$unit.blood" > "$dest/slot${i}_$unit.blood"
    done
    for file in account_platform.h account.m; do
        if [ -L "$dir/$file" ] || { [ -e "$dir/$file" ] && [ ! -f "$dir/$file" ]; }; then
            echo "Invalid optional binding: $file" >&2
            exit 1
        fi
    done
    if [ -f "$dir/account_platform.h" ]; then cp "$dir/account_platform.h" "$dest/slot${i}_platform.h"; fi
    header="$dir/account.h"
    if [ "$target" = profile ]; then header="$dir/tests/mock-account.h"; fi
    for unit in "$native" "$mac"; do
        for symbol in account_action account_read room_credentials room_keychain fake_calls; do
            echo "#define $symbol slot${i}_$symbol" >> "$unit"
        done
        if [ "$unit" = "$native" ]; then
            sed "s/^#include \"account_platform.h\"/#include \"slot${i}_platform.h\"/" "$header" >> "$unit"
        elif [ -f "$dir/account.m" ]; then
            cat "$dir/account.m" >> "$unit"
        fi
        echo >> "$unit"
        for symbol in account_action account_read room_credentials room_keychain fake_calls; do
            echo "#undef $symbol" >> "$unit"
        done
    done
done
{
    echo "static int account_select(uint64_t slot){if(slot>=$count)return 0;selected_adapter=slot;return 1;}"
    echo 'static size_t account_read(uint8_t *out,size_t cap){'
    for i in "${!adapters[@]}"; do echo "if(selected_adapter==$i)return slot${i}_account_read(out,cap);"; done
    echo 'return 0;}'
    echo 'static uint64_t account_action(uint64_t op,uint64_t site,const uint8_t *data,size_t n){'
    for i in "${!adapters[@]}"; do echo "if(selected_adapter==$i)return slot${i}_account_action(op,site,data,n);"; done
    echo 'return 0;}'
    if [ "$target" = profile ]; then
        echo 'static unsigned adapter_calls(void){'
        for i in "${!adapters[@]}"; do echo "if(selected_adapter==$i)return slot${i}_fake_calls;"; done
        echo 'return 0;}'
    fi
} >> "$native"
{
    for hook in id name host; do
        params=slot:u64
        args=''
        if [ "$hook" = host ]; then params=slot:u64,site:u64; args=site; fi
        echo "fn adapter_$hook($params) -> str {"
        for i in "${!adapters[@]}"; do echo "    if slot==${i}u64 { return slot${i}_$hook($args) }"; done
        echo '    ""'
        echo '}'
    done
    for hook in action poll; do
        params='mut db:Library'
        args='mut db'
        if [ "$hook" = action ]; then params="$params,op:u64,i:u64"; args="$args,op,i"; fi
        echo "fn adapter_$hook($params) needs { LibraryHost, std.sys.Fs } {"
        echo '    let slot=db.account.slot'
        echo '    if request(76u64,slot,"")!=1u64 { return }'
        for i in "${!adapters[@]}"; do echo "    if slot==${i}u64 { slot${i}_$hook($args); return }"; done
        echo '}'
    done
} >> "$blood"

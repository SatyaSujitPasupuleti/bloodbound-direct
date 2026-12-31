#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
root="$PWD/.build"
export BLOOD_CACHE_DIR="${BLOOD_CACHE_DIR:-$(mktemp -d)}"
blood=${BLOOD:-blood}
tree="$root/blood-0.0.25"
if [ ! -f "$tree/LICENSE" ]; then
    echo "Run bash scripts/setup.sh with the Blood source archive first." >&2
    exit 1
fi
case "${1:-}" in
    ""|test|runtime|profile|live|preview|transfer|panels|prefetch|icon) ;;
    *) echo "Unknown build target $1" >&2; exit 1 ;;
esac
bash scripts/resources.sh
. scripts/packages.sh
workspace="$root/room"
dest="$workspace/src"
mkdir -p "$dest"
# Recreate the generated package so removed sources cannot linger.
for file in "$dest"/*; do
    if [ -f "$file" ]; then unlink "$file"; fi
done
cp src/* "$dest/"
bash scripts/adapter.sh "$dest" "${1:-}"
name=BloodRoom
if [ "${1:-}" = icon ]; then
  name=BloodIcon
  sed 's/{ start() }/{ make_icon() }/' src/main.blood > "$dest/main.blood"
  cat scripts/icon.blood >> "$dest/main.blood"
fi
if [ "${1:-}" = test ]; then
  name=BloodCheck
  sed -e 's/1140\.0/890.0/g;s/800\.0/620.0/g' -e '/    let ev: buf/,/^    0u8$/c\
    exercise(mut sh,mut scene,mut state)\
    0u8' "$dest/main.blood" > "$dest/main.tmp"
  cat "$dest/main.tmp" > "$dest/main.blood"
  sed -e '/let text = ui.OutlineText/d' -e 's/w.step_with(s,mut sh,.*draw)/w.step_host(s,mut sh)/' -e 's/needs { LibraryHost/needs { std.os.Libc, LibraryHost/g' tests/exercise.blood >> "$dest/main.blood"
fi
if [ "${1:-}" = runtime ]; then
  name=BloodRuntime
  sed 's/{ start() }/{ runtime_test(); 0u8 }/' src/main.blood > "$dest/main.blood"
  cat tests/runtime.blood >> "$dest/main.blood"
  cp tests/runtime-fixture.h "$dest/"
  sed '/^static int rt_account_start/i\
#include "runtime-fixture.h"
  /rt_erase(form/i\
    if(ok)fake_reply(op,form,url);
  s/if(getenv("BLOODBOUND_TEST")||getenv("BLOODBOUND_PROFILE_TEST"))return 0;/if(!getenv("BLOODBOUND_PROFILE_TEST"))abort();/' src/runtime.h > "$dest/runtime.h"
  sed '/^uint64_t room_action.*{/a\
    if(op==97){clear_result=arg;return 1;}\
    if(op==98)return calls;\
    if(op==99){memset(runtime_sessions,0,sizeof runtime_sessions);return 1;}\
    if(op==73){fixture_file(&repo_job,"ACCOUNT_FIXTURE");return 1;}\
    if(op==33){if(!destination[0]||size!=strlen("https://files.example.org/title.epub")||memcmp(data,"https://files.example.org/title.epub",size))abort();fixture_file(&epub,"BOOK_FIXTURE");epub_status=2;return 1;}
  ' src/bridge.c > "$dest/bridge.c"
fi
if [ "${1:-}" = profile ]; then
  name=BloodProfile
  sed 's/{ start() }/{ profile_test(); 0u8 }/' src/main.blood > "$dest/main.blood"
  cat tests/profile.blood tests/covers.blood >> "$dest/main.blood"
  if [ -n "${BLOODBOUND_ADAPTERS:-${BLOODBOUND_ADAPTER:-}}" ]; then
    sed '/if(op>=30)/i\
    if(op==98)return adapter_calls(); if(op==33)abort();
' src/bridge.c > "$dest/bridge.c"
    if [ -n "${BLOODBOUND_ADAPTERS:-}" ]; then
      cat tests/registry.blood >> "$dest/main.blood"
    else
      cat "$BLOODBOUND_ADAPTER/tests/profile.blood" >> "$dest/main.blood"
    fi
  else
    echo 'fn adapter_tests() { assert adapter_count()==0u64 }' >> "$dest/main.blood"
  fi
fi
if [ "${1:-}" = prefetch ]; then
  name=BloodPrefetch
  sed 's/{ start() }/{ prefetch_test(); 0u8 }/' src/main.blood > "$dest/main.blood"
  cat tests/prefetch.blood >> "$dest/main.blood"
fi
if [ "${1:-}" = live ]; then
  name=BloodLive
  sed 's/{ start() }/{ live_check(); 0u8 }/' src/main.blood > "$dest/main.blood"
  cat tests/live.blood >> "$dest/main.blood"
fi
if [ "${1:-}" = preview ]; then
  name=BloodPreview
  sed '/    let ev: buf/,/^    0u8$/c\
    preview_search(mut sh,mut scene,mut state)\
    0u8' src/main.blood > "$dest/main.blood"
  cat tests/preview.blood >> "$dest/main.blood"
fi
if [ "${1:-}" = transfer ]; then
  name=BloodTransfer
  sed 's/{ start() }/{ transfer_test(); 0u8 }/' src/main.blood > "$dest/main.blood"
  cat tests/transfer.blood >> "$dest/main.blood"
fi
if [ "${1:-}" = panels ]; then
  name=BloodPanels
  sed -e "s/1140\.0/${PANEL_WIDTH:-890}.0/g;s/800\.0/${PANEL_HEIGHT:-620}.0/g" -e '/    let ev: buf/,/^    0u8$/c\
    panel_test(mut sh,mut scene,mut state)\
    0u8' src/main.blood > "$dest/main.blood"
  cat tests/panels.blood >> "$dest/main.blood"
  cp tests/cover-fixture.h "$dest/"
  sed '/^uint64_t room_read/i\
#include "cover-fixture.h"
  /^uint64_t room_read.*{/a\
    if(delayed_cover() && mode==6 && index==4)return 0;\
    if(delayed_cover() && mode==12)return fixture_jpeg(out,cap);
  /^uint64_t room_action.*{/a\
    if(op==99)return atoi(getenv("BLOODBOUND_PAGE")?getenv("BLOODBOUND_PAGE"):"0");\
    if(delayed_cover()){\
      if(op==68 && arg==4)return 0;\
      if(op==96)return warmed;\
      if(op==97){delivered=1;return 0;}\
      if(op==66){warmed=1;return 1;}if(op==69)return delivered;\
    }
' src/bridge.c > "$dest/bridge.c"
fi
# Only instrument the two graphical test targets with synthetic jackets.
case "${1:-}" in
    test|panels)
        cp tests/jackets.h "$dest/"
        sed '/^uint64_t room_read/i\
#include "jackets.h"
        /^uint64_t room_read.*{/a\
    if(mode==6 && index<13 && fixture_enabled(index))return fixture_cover(out,cap,index);
        /^uint64_t room_action.*{/a\
    if(op==68 && arg<13 && fixture_enabled(arg))return 1;
' "$dest/bridge.c" > "$dest/bridge.tmp"
        mv "$dest/bridge.tmp" "$dest/bridge.c"
        ;;
esac
if [ "$(uname)" = Darwin ] && [ -z "${BLOOD_TARGET:-}" ]; then
  cp scripts/cc "$root/cc"
  export BLOOD_CC="$root/cc"
  clang -mmacosx-version-min=15.0 -c scripts/probe.s -o "$root/probe.o"
fi
case "$(uname)" in
  MINGW*|MSYS*|CYGWIN*)
    name="$name.exe"
    export BLOOD_CACHE_DIR="$(cygpath -am "$BLOOD_CACHE_DIR")"
    ;;
esac
cp workspace.blood package.lock "$workspace/"
cd "$workspace"
if [ -n "${BLOOD_TARGET:-}" ]; then
  case "$BLOOD_TARGET" in
    x86_64-unknown-linux-gnu|aarch64-unknown-linux-gnu|x86_64-pc-windows-msvc|aarch64-pc-windows-msvc) ;;
    *) echo "Unsupported cross target $BLOOD_TARGET" >&2; exit 1 ;;
  esac
  out="$root/cross/$BLOOD_TARGET"
  mkdir -p "$out"
  "$blood" --frozen build room.main --target "$BLOOD_TARGET" --emit ir -o "$out/$name.ll"
elif [ "$(uname)" = Darwin ] && ! printf '#if !defined(__has_embed)\n#error unsupported\n#endif\n' | clang -std=c23 -E -x c - >/dev/null 2>&1; then
  ir=$(mktemp -d "$root/mac.XXXXXX")
  trap 'rm -rf "$ir"' EXIT
  "$blood" --frozen build room.main --emit ir -o "$ir/app.ll"
  bash "$root/../scripts/link-macos.sh" "$ir/app.ll" "$root/$name" "$root/probe.o"
else
  "$blood" --frozen build room.main --opt 0 -o "$root/$name"
fi

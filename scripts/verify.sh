#!/bin/sh
set -eu
export BLOOD_CACHE_DIR="${BLOOD_CACHE_DIR:-$(mktemp -d)}"
cd "$(dirname "$0")/.."
if [ -f ../bloodbound-extensions/catalog.json ]; then cmp ../bloodbound-extensions/catalog.json resources/catalog.json; fi
bash tests/packages.sh
bash tests/package-resources.sh
bash scripts/resources.sh
cd .build
temp=$(mktemp -d)
cc ../tests/test-covers.c -lcurl -o "$temp/cover-test"
"$temp/cover-test"
bash ../scripts/build.sh profile
printf stale > "$temp/.bloodbound-room.tsv.tmp"
BLOODBOUND_PROFILE_TEST=1 HOME="$temp" LOCALAPPDATA="$temp" ./BloodProfile
[ "$(cat "$temp/.bloodbound-room.tsv.tmp")" = stale ]
# Empty and symlinked profiles must never become first-launch saves.
mkdir "$temp/empty" "$temp/linked"
: > "$temp/empty/.bloodbound-room.tsv"
cp "$temp/.bloodbound-room.tsv" "$temp/link-target"
ln -s "$temp/link-target" "$temp/linked/.bloodbound-room.tsv"
for home in "$temp/empty" "$temp/linked"; do
    BLOODBOUND_PROFILE_TEST=1 BLOODBOUND_PROFILE_CASE=locked HOME="$home" LOCALAPPDATA="$home" ./BloodProfile
done
test ! -s "$temp/empty/.bloodbound-room.tsv"
test -L "$temp/linked/.bloodbound-room.tsv"
cmp "$temp/.bloodbound-room.tsv" "$temp/link-target"
# Profile safety checks use disposable homes.
mkdir "$temp/large" "$temp/unreadable" "$temp/import"
profile="$temp/large/.bloodbound-room.tsv"
{
    printf 'profile\t1\t0\t0\t0\t0\t0\t0\t0\t0\t0\t0\t0\n'
    printf 'local-402\t'
    dd if=/dev/zero bs=1000000 count=4 2>/dev/null | tr '\000' A
    printf '\tFixture\tLITERATURE\t\t\t\t0\t0\tread\t0\tLocal\tmanual\t0'
} > "$profile"
cp "$profile" "$temp/original"
mkdir "$temp/unreadable/.bloodbound-room.tsv"
for home in "$temp/large" "$temp/unreadable"; do
    BLOODBOUND_PROFILE_TEST=1 BLOODBOUND_PROFILE_CASE=locked HOME="$home" LOCALAPPDATA="$home" ./BloodProfile
done
cmp "$profile" "$temp/original"
{
    printf 'Title,Author,Exclusive Shelf\nExisting,Fixture,currently-reading\n'
    dd if=/dev/zero bs=1000000 count=4 2>/dev/null | tr '\000' A
    printf ',Fixture,read\n'
} > "$temp/import.csv"
BLOODBOUND_PROFILE_TEST=1 BLOODBOUND_PROFILE_CASE=rollback BLOODBOUND_TEST_CSV="$temp/import.csv" \
    HOME="$temp/import" LOCALAPPDATA="$temp/import" ./BloodProfile
# A successful read of a malformed file must still prevent replacement.
mkdir "$temp/damaged" "$temp/shared"
header='profile\t1\t0\t0\t0\t0\t0\t0\t0\t0\t0\t0\t0\n'
for record in 'local-402\tRecoverable\tExample\tLITERATURE\t\t\t\t0\t0\tread\t0\tLocal\tmanual' \
              'kindle\t\0377' 'source\t1\t{}' 'unknown\tsetting' 'profile\t1' 'adapter\ttest-source\t1\tinvalid'; do
    printf '%b%b' "$header" "$record" > "$temp/original"
    cp "$temp/original" "$temp/damaged/.bloodbound-room.tsv"
    BLOODBOUND_PROFILE_TEST=1 BLOODBOUND_PROFILE_CASE=locked HOME="$temp/damaged" LOCALAPPDATA="$temp/damaged" ./BloodProfile
    cmp "$temp/original" "$temp/damaged/.bloodbound-room.tsv"
done

printf 'profile\t1\n' > "$temp/original"
cp "$temp/original" "$temp/damaged/.bloodbound-room.tsv"
BLOODBOUND_PROFILE_TEST=1 BLOODBOUND_PROFILE_CASE=locked HOME="$temp/damaged" LOCALAPPDATA="$temp/damaged" ./BloodProfile
cmp "$temp/original" "$temp/damaged/.bloodbound-room.tsv"

# Start two real processes from the same revision. Synchronize on the read,
# verify the stale edit is refused, then retry after reopening.
(
    export HOME="$temp/shared" LOCALAPPDATA="$temp/shared" BLOODBOUND_PROFILE_TEST=1
    export BLOODBOUND_TEST_MARKER="$temp/loaded"
    file="$HOME/.bloodbound-room.tsv"
    printf '%b' "$header" > "$file"
    BLOODBOUND_PROFILE_CASE=late ./BloodProfile &
    late=$!
    attempt=0
    while [ "$attempt" -lt 200 ]; do
        attempt=$((attempt+1))
        if [ -f "$BLOODBOUND_TEST_MARKER" ]; then break; fi
        sleep 0.05
    done
    test -f "$BLOODBOUND_TEST_MARKER"
    BLOODBOUND_PROFILE_CASE=first ./BloodProfile
    wait "$late"
    grep -q 'First book' "$file"
    if grep -q 'Second book' "$file"; then exit 1; fi
    BLOODBOUND_PROFILE_CASE=retry ./BloodProfile
    grep -q 'First book' "$file"
    grep -q 'Second book' "$file"
)
# End profile safety checks
bash ../scripts/check-mail.sh
if [ "$(uname)" = Darwin ] || [ "$(uname)" = Linux ]; then
    cc ../tests/test-storage.c -o "$temp/storage-test"
    "$temp/storage-test"
fi
bash ../scripts/check-adapters.sh
bash ../scripts/check-runtime.sh
if [ "$(uname)" = Darwin ]; then
    if [ -n "${BLOODBOUND_ADAPTER:-}" ]; then
        clang -I"$BLOODBOUND_ADAPTER" -I../src "$BLOODBOUND_ADAPTER/tests/test-account.c" -lcurl -o BloodAccountTest
        ./BloodAccountTest
    fi
    clang -fobjc-arc -framework AppKit -framework UniformTypeIdentifiers ../tests/test-mail.m -o BloodMailTest
    ./BloodMailTest
    clang -fobjc-arc -framework AppKit -framework WebKit ../tests/test-store.m -o "$temp/store"
    "$temp/store"
fi
bash ../scripts/build.sh test
BLOODBOUND_TEST=1 ./BloodCheck --headless-render "$PWD/check.png" --frames 3
bash ../scripts/build.sh
# The same viewport must be pixel-identical with absent, warm or damaged cache.
render_room() {
    BLOODBOUND_TEST=1 BLOODBOUND_ART_TEST="$temp/art" ./BloodRoom --headless-render "$1" --frames 3
}
render_room "$PWD/preview.png"
test -s "$temp/art/room-v1/felt.rgba"
test "$(find "$temp/art/room-v1" -name '*-160.rgba' | wc -l)" -gt 0
render_room "$temp/warm.png"
cmp preview.png "$temp/warm.png"
printf truncated > "$temp/art/room-v1/felt.rgba"
render_room "$temp/repaired.png"
cmp preview.png "$temp/repaired.png"
test "$(wc -c < "$temp/art/room-v1/felt.rgba")" -eq 3648000
bash ../scripts/build.sh panels
for page in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 36 50 51 52 53 54 55 56 57 58; do
  BLOODBOUND_TEST=1 BLOODBOUND_PAGE="$page" ./BloodPanels --headless-render "$PWD/panel$page.png" --frames 3
done
# A delayed JPEG must settle to the same pixels as a prefetched selection.
cmp panel53.png panel54.png
# Repeat the compact shelf with its independent spine size.
BLOODBOUND_ART_TEST="$temp/art" BLOODBOUND_TEST=1 BLOODBOUND_PAGE=16 ./BloodPanels --headless-render "$temp/compact.png" --frames 3
test "$(find "$temp/art/room-v1" -name '*-136.rgba' | wc -l)" -gt 0
cmp panel16.png "$temp/compact.png"

#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
unset BLOODBOUND_ADAPTER BLOODBOUND_ADAPTERS
bash scripts/build.sh runtime
export ACCOUNT_FIXTURE=${1:-"$PWD/tests/accounts.json"}
temp=$(mktemp -d)
folder="$temp/Book Tests"
mkdir -p "$folder/META-INF"
printf 'application/epub+zip\r\n' > "$folder/mimetype"
printf '<container><rootfiles><rootfile full-path="book.opf"/></rootfiles></container>' > "$folder/META-INF/container.xml"
printf '<package/>' > "$folder/book.opf"
dd if=/dev/zero of="$folder/image.bin" bs=1024 count=1580 2>/dev/null
(cd "$folder" && zip -q -0 Fixture.epub mimetype image.bin && zip -q -9 Fixture.epub META-INF/container.xml book.opf)
cp "$folder/Fixture.epub" "$folder/Expected.epub"
printf '\r\n' >> "$folder/Fixture.epub"
printf original > "$folder/The Love Hypothesis.epub"
cd .build
HOME="$temp" LOCALAPPDATA="$temp" BOOK_FIXTURE="$folder/Fixture.epub" BLOODBOUND_PROFILE_TEST=1 ./BloodRuntime
log="$temp/.bloodbound-room.tsv.diagnostics.log"
grep -Eq '^t_ms=[0-9]+ epub.saved_without_padding bytes=[1-9][0-9]*$' "$log"
if grep -Eqi 'https?://|fixture|hypothesis|@|reader|cookie|token' "$log"; then exit 1; fi
test "$(cat "$folder/The Love Hypothesis.epub")" = original
cmp "$folder/Expected.epub" "$folder/The Love Hypothesis (2).epub"
test -z "$(find "$folder" -name '*blood-tmp-*' -print)"
echo "Runtime import, login, restart, matching, EPUB save and removal passed"

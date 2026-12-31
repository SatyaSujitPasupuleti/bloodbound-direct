#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
temp=$(mktemp -d)
folder="$temp/Book Tests"
mkdir -p "$folder/META-INF"
if [ "$#" = 1 ]; then
    cp "$1" "$folder/Fixture.epub"
else
    printf 'application/epub+zip' > "$folder/mimetype"
    printf '<container><rootfiles><rootfile full-path="book.opf"/></rootfiles></container>' > "$folder/META-INF/container.xml"
    printf '<package/>' > "$folder/book.opf"
    (cd "$folder" && zip -q -0 Fixture.epub mimetype META-INF/container.xml book.opf)
fi
(cd "$root/.build" && BLOODBOUND_PROFILE_TEST=1 HOME="$temp" LOCALAPPDATA="$temp" ./BloodProfile)
draft="$folder/Fixture.epub.eml"
cmp "$draft" "$folder/Fixture.epub (2).eml"
grep -q '^X-Unsent: 1' "$draft"
grep -q '^To: reader@kindle.com' "$draft"
grep -q '^Content-Type: application/epub+zip' "$draft"
tr -d '\r' < "$draft" | awk '/^Content-Transfer-Encoding: base64/{copy=1;next} /^--Bloodbound_Draft_1--/{exit} copy && NF {print}' | openssl base64 -d > "$folder/attachment"
cmp "$folder/Fixture.epub" "$folder/attachment"
echo "Unsent message and EPUB attachment verified"

#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
bash scripts/icon.sh
cd .build
target="Bloodbound Direct.app"
# File providers may mark even a newly created .app in Documents.
stage=$(mktemp -d "${TMPDIR:-/tmp}/bloodbound-package.XXXXXX")
app="$stage/$target"
export COPYFILE_DISABLE=1
root="$app/Contents"
mkdir -p "$root/MacOS" "$root/Resources"
cp BloodRoom "$root/MacOS/"
cp Bloodbound.icns "$root/Resources/"
bash ../scripts/package-resources.sh "$root/Resources"
cp blood-0.0.25/LICENSE "$root/Resources/Blood-LICENSE"
cp blood-0.0.25/{THIRD-PARTY-NOTICES.md,UNICODE-LICENSE.txt} ../LICENSE "$root/Resources/"
cat > "$root/MacOS/Launch" <<'LAUNCH'
#!/bin/sh
cd "$(dirname "$0")/../Resources" || exit 1
exec ../MacOS/BloodRoom "$@"
LAUNCH
chmod +x "$root/MacOS/Launch"
cat > "$root/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.bloodbound.direct.online</string>
<key>CFBundleExecutable</key><string>Launch</string>
<key>CFBundleName</key><string>Bloodbound Direct</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>NSHighResolutionCapable</key><true/>
<key>LSMinimumSystemVersion</key><string>15.0</string>
</dict></plist>
PLIST
if [ -f "$root/Resources/Bloodbound.icns" ]; then
    plutil -insert CFBundleIconFile -string Bloodbound.icns "$root/Info.plist"
fi
codesign --force -s - "$root/MacOS/BloodRoom"
clear_finder_info() {
    if xattr -p com.apple.FinderInfo "$1" >/dev/null 2>&1; then
        xattr -d com.apple.FinderInfo "$1"
    fi
}
clear_finder_info "$app"
codesign --force -s - "$app"
codesign --verify --deep --strict "$app"
# Keep the backup on the destination volume for rollback.
backup=$(mktemp -d .previous.XXXXXX)
# Only replace the previous build once the complete new bundle verifies.
if [ -e "$target" ]; then
    mv "$target" "$backup/previous.app"
fi
verify_installed() {
    # File providers can attach FinderInfo asynchronously after the move.
    for attempt in 1 2 3; do
        clear_finder_info "$target" || return 1
        sleep 3
        if xattr -p com.apple.FinderInfo "$target" >/dev/null 2>&1; then continue; fi
        codesign --verify --deep --strict "$target" && return 0
        return 1
    done
    return 1
}
if ! mv "$app" "$target" || ! verify_installed; then
    if [ -e "$target" ]; then mv "$target" "$backup/failed.app"; fi
    if [ -d "$backup/previous.app" ]; then mv "$backup/previous.app" "$target"; fi
    exit 1
fi
if [ -d "$backup/previous.app" ]; then
    rm -rf "$backup/previous.app"
fi
rmdir "$stage" "$backup"

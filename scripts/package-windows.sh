#!/bin/bash
# Create an internal portable test kit. No installer, account or upload.
set -euo pipefail
cd "$(dirname "$0")/.."
arch=${1:?pass x86_64 or aarch64}
case "$arch" in
  x86_64) dll=libcurl-x64.dll ;;
  aarch64) dll=libcurl-arm64.dll ;;
  *) exit 1 ;;
esac
dir=".build/cross/$arch-pc-windows-msvc"
kit=$(mktemp -d .build/kit.XXXXXX)
run="$kit/run"
tree=.build/blood-0.0.25
fixture=blood-0.0.25/pkg/image/fixtures/jpeg
mkdir -p "$run/$fixture" "$kit/tests" "$kit/notices"
for name in BloodRoom BloodProfile BloodCheck BloodPrefetch; do
    cp "$dir/$name.ll/BloodRoom.exe" "$run/$name.exe"
done
cp "$dir/BloodRoom.ll/"{"$dll",curl-ca-bundle.crt} "$run/"
bash scripts/package-resources.sh "$run"
cp ".build/$fixture/baseline.jpg" "$run/$fixture/"
cp tests/{sample.csv,source.json} "$kit/tests/"
cp LICENSE "$kit/"
cp "$tree"/{LICENSE,UNICODE-LICENSE.txt,THIRD-PARTY-NOTICES.md} "$kit/notices/"
cp -R "${CURL_ROOT:?set CURL_ROOT}"/{COPYING.txt,dep} "$kit/notices/"
cp scripts/test-windows.cmd "$kit/"
printf '%s\r\n' '@echo off' 'echo Experimental Windows build' 'cd /d "%~dp0run" || exit /b 1' 'BloodRoom.exe' > "$kit/start.cmd"
printf '%s\r\n' "Bloodbound Direct - experimental Windows $arch test build" \
  'Extract the entire folder. Run test-windows.cmd from a command prompt.' \
  'For two public Open Library cover requests run test-windows.cmd --online.' \
  'Run start.cmd to open the app. Requires Direct3D 12 with Shader Model 6.' \
  'Unsigned internal test build. No installer. Do not redistribute.' \
  'CA certificates from https://curl.se/ca/cacert.pem (Mozilla, MPL 2.0).' > "$kit/README.txt"
(cd "$kit" && zip -q -X -r bundle.zip run tests notices LICENSE README.txt start.cmd test-windows.cmd)
mv "$kit/bundle.zip" ".build/Bloodbound-Windows-$arch.zip"

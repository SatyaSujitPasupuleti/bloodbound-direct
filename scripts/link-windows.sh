#!/bin/bash
# Link Blood x64 or ARM64 Windows IR with LLVM-MinGW on the host.
set -euo pipefail
cd "${1:?pass the Windows IR directory}"
case "$(sed -n 's/^target: //p' MANIFEST.txt)" in
    x86_64-pc-windows-msvc) arch=x86_64; cpu=x86-64-v3; dll=libcurl-x64.dll ;;
    aarch64-pc-windows-msvc) arch=aarch64; cpu=armv8-a+lse+crypto; dll=libcurl-arm64.dll ;;
    *) echo "Expected Windows x64 or ARM64 IR" >&2; exit 1 ;;
esac
export cpu
export CC=${CC:-$arch-w64-mingw32-clang}
curl=${CURL_ROOT:?set CURL_ROOT to an absolute path to the unpacked matching Windows curl distribution}
ca=${CA_BUNDLE:?set CA_BUNDLE to an absolute path to the verified Mozilla CA file}
test -s "$ca"
mkdir -p obj
printf '%s\n' *.ll | xargs -P 4 -I{} sh -c '"$CC" -Wno-override-module -O0 -march="$cpu" -c "$1" -o "obj/$1.o"' _ {}
"$CC" -c native/p0000/bridge.c -I"$curl/include" -o obj/bridge.o
for source in native/p0001/win/*.c native/p0001/linux/wayland_stubs.c; do
    "$CC" -std=c23 -D_WIN32_WINNT=0x0A00 -DWINVER=0x0A00 -DNTDDI_VERSION=0x0A00000C -DWIN32_LEAN_AND_MEAN -DNOMINMAX -DUNICODE -D_UNICODE -DCOBJMACROS \
        -c "$source" -o "obj/$(basename "$source").o"
done
"$CC" -o BloodRoom.exe obj/*.o "$curl/lib/libcurl.dll.a" -ladvapi32 -lcredui -lshell32 \
    -ld3d12 -ldxgi -ldwrite -ldcomp -ldwmapi -limm32 -lole32 -loleaut32 -ldxguid \
    -luser32 -lgdi32 -luuid -lws2_32 -lbcrypt -lntdll -luserenv -lsynchronization
cp "$curl/bin/$dll" .
cp "$ca" curl-ca-bundle.crt

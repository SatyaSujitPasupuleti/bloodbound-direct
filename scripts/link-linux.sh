#!/bin/bash
# Link a Blood --emit ir directory on Linux with a matching native CPU.
set -euo pipefail
cd "${1:?pass the Linux IR directory}"
export CC=${CC:-clang}
wgpu=${WGPU_ROOT:-/usr/local}
mkdir -p obj
printf '%s\n' *.ll | xargs -P 4 -I{} sh -c '"$CC" -Wno-override-module -O0 -fPIC -c "$1" -o "obj/$1.o"' _ {}
"$CC" -I/usr/include/freetype2 -I/usr/include/harfbuzz -c native/p0000/bridge.c -o obj/bridge.o
ui=native/p0001/linux
for source in wayland_stubs shell_linux wgpu_linux text_linux a11y_linux protocols_linux; do
    "$CC" -std=c23 -I/usr/include/freetype2 -I/usr/include/harfbuzz -I"$wgpu/include" -I"$ui" -I"$ui/third_party" -I"$ui/../mac" -c "$ui/$source.c" -o "obj/$source.o"
done
"$CC" -fuse-ld=lld -o BloodRoom obj/*.o -L"$wgpu/lib" -Wl,-rpath,'$ORIGIN/lib' \
    -lcurl -lwayland-client -lxkbcommon -lxcb -lxcb-randr -lwgpu_native -lharfbuzz \
    -lfontconfig -lfreetype -ldbus-1 -lm -ldl -lpthread

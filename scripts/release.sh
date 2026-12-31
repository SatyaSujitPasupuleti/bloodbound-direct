#!/bin/bash
# Release packaging only. No GitHub token, signing credentials or uploads.
set -euo pipefail
cd "$(dirname "$0")/.."
tag=${GITHUB_REF_NAME:?set a version tag}
[[ "$tag" =~ ^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-(alpha|beta|rc)\.[1-9][0-9]*)?$ ]] || exit 2
prefix="Bloodbound-Direct-$tag"
out="$PWD/out/release"
inputs="$PWD/out/linux-inputs"
mkdir -p "$out" "$inputs" .build
work=$(mktemp -d "$PWD/.build/release.XXXXXX")
export COPYFILE_DISABLE=1
unset BLOODBOUND_ADAPTER BLOODBOUND_ADAPTERS BLOOD_TARGET CC

fetch() {
    curl --proto '=https' --proto-redir '=https' --retry 3 -fsSL "$1" -o "$work/$2"
    if command -v sha256sum >/dev/null; then
        (cd "$work" && echo "$3  $2" | sha256sum -c -)
    else
        (cd "$work" && echo "$3  $2" | shasum -a 256 -c -)
    fi
}

stage_app() {
    mkdir "$work/$1"
    bash scripts/package-resources.sh "$work/$1"
    cp LICENSE "$work/$1/"
    cp -R "$work/notices" "$work/$1/"
}

windows() {
    local arch=$1 cpu=$2 suffix=$3 hash=$4
    local curl="curl-8.24.0_5-win64$suffix-mingw"
    local target="$cpu-pc-windows-msvc"
    local ir=".build/cross/$target/BloodRoom.ll"
    local name="$prefix-Windows-$arch-experimental"
    local app="$work/$name"
    fetch "https://curl.se/windows/dl-8.24.0_5/$curl.zip" "$curl.zip" "$hash"
    unzip -q "$work/$curl.zip" -d "$work"
    export CURL_ROOT="$work/$curl"
    BLOOD_TARGET="$target" bash scripts/build.sh
    bash scripts/link-windows.sh "$ir"
    stage_app "$name"
    llvm-strip -o "$app/BloodRoom.exe" "$ir/BloodRoom.exe"
    cp "$ir/libcurl-$arch.dll" "$ir/curl-ca-bundle.crt" "$app/"
    cp "$CURL_ROOT/COPYING.txt" "$app/notices/curl.txt"
    local f
    for f in "$CURL_ROOT"/dep/*/{COPYING,LICENSE,NOTICE}*; do
        [[ -f "$f" ]] || continue
        mkdir -p "$app/notices/$(basename "$(dirname "$f")")"
        cp "$f" "$app/notices/$(basename "$(dirname "$f")")/"
    done
    printf '%s\r\n' '@echo off' 'cd /d "%~dp0" || exit /b 1' 'BloodRoom.exe' > "$app/start.cmd"
    cat > "$app/README.txt" <<EOF
Bloodbound Direct $tag for Windows $arch (experimental, unsigned)
Extract the full archive and open start.cmd. Requires Direct3D 12 and Shader Model 6.
The x64 build requires x86-64-v3. ARM64 requires ARMv8-A with LSE and crypto extensions.
Includes curl 8.24.0_5 and Mozilla CA certificates from https://curl.se/docs/caextract.html (MPL 2.0).
EOF
    llvm-objdump -p "$app/BloodRoom.exe" | grep -i "DLL Name: libcurl-$arch.dll"
    (cd "$work" && zip -q -X -r "$out/$name.zip" "$name")
    unzip -tq "$out/$name.zip"
}

mac() {
    local tree=.build/blood-0.0.25
    # Blood rejects compiler caches inside a Git checkout.
    BLOOD_CACHE_DIR=$(mktemp -d)
    export BLOOD_CACHE_DIR
    trap 'rm -rf "$BLOOD_CACHE_DIR"' EXIT
    mkdir "$work/toolchain" "$work/notices"
    fetch https://github.com/anomalyco/blood/releases/download/v0.0.25/blood-0.0.25-macos-arm64.tar.gz blood.tgz \
        d480f13c805a11a829297fd5dcc9cb0cef71fbcbbacae87725dd3edaabdbe566
    tar xzf "$work/blood.tgz" -C "$work/toolchain"
    export BLOOD="$work/toolchain/blood"
    fetch https://github.com/anomalyco/blood/archive/refs/tags/v0.0.25.tar.gz source.tgz \
        26bbe6ab2fc277aca02817b9020e592d89e1af0b32552dfbc6a0aa7e460205ca
    bash scripts/setup.sh "$work/source.tgz"
    cp "$tree"/{LICENSE,UNICODE-LICENSE.txt,THIRD-PARTY-NOTICES.md} "$work/notices/"
    bash scripts/verify.sh
    bash scripts/package.sh
    local name="$prefix-macOS-arm64.zip"
    ditto -c -k --keepParent ".build/Bloodbound Direct.app" "$out/$name"
    ditto -xk "$out/$name" "$work/check"
    local app="$work/check/Bloodbound Direct.app"
    codesign --verify --deep --strict "$app"
    BLOODBOUND_TEST=1 "$app/Contents/MacOS/Launch" --headless-render "$work/mac.png" --frames 3
    test -s "$work/mac.png"

    local cpu target
    for cpu in x86_64 aarch64; do
        target="$cpu-unknown-linux-gnu"
        BLOOD_TARGET="$target" bash scripts/build.sh
        tar --no-xattrs -czf "$inputs/$cpu.tar.gz" -C ".build/cross/$target" BloodRoom.ll -C "$work" notices
    done
    fetch https://github.com/mstorsjo/llvm-mingw/releases/download/20261215/llvm-mingw-20261215-ucrt-macos-universal.tar.xz mingw.tar.xz \
        b4351e7d29b9b0a706802a29e9006b0c617e06608d8d781d521d463c783bf46c
    tar xf "$work/mingw.tar.xz" -C "$work"
    export PATH="$work/llvm-mingw-20261215-ucrt-macos-universal/bin:$PATH"
    fetch https://curl.se/ca/cacert-2026-12-03.pem ca.pem \
        e356a5219f234da64b8589947e3a6f1ed9fc0906358c8d354d804bf3c0ff2f12
    export CA_BUNDLE="$work/ca.pem"
    windows x64 x86_64 '' 601c5d07538d7dfe3350f4c73c6ed6a49b21a6cf2c8d072fb609fb1cb8340042
    windows arm64 aarch64 a f9811a3961161c2265bdacc403ea09b52148dfc7e5c73c49882dbf8fade5d0ac
}

linux() {
    local cpu=$1 arch hash
    test "$(uname -m)" = "$cpu"
    case "$cpu" in
        x86_64) arch=x64; hash=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a ;;
        aarch64) arch=arm64; hash=015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a ;;
        *) exit 2 ;;
    esac
    tar xzf "$inputs/$cpu.tar.gz" -C "$work"
    grep -Fx "target: $cpu-unknown-linux-gnu" "$work/BloodRoom.ll/MANIFEST.txt"
    fetch "https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-$cpu-release.zip" gpu.zip "$hash"
    fetch https://raw.githubusercontent.com/gfx-rs/wgpu-native/v29.0.1.1/LICENSE.MIT wgpu-MIT \
        c7fea58d1cfe49634cd92e54fc10a9d871f4b275321a4cd8c09e449122caaeb4
    unzip -q "$work/gpu.zip" -d "$work/gpu"
    CC=clang-19 WGPU_ROOT="$work/gpu" bash scripts/link-linux.sh "$work/BloodRoom.ll"
    local name="$prefix-Linux-$arch-experimental"
    local app="$work/$name"
    stage_app "$name"
    mkdir "$app/lib"
    cp "$work/BloodRoom.ll/BloodRoom" "$app/"
    cp "$work/gpu/lib/libwgpu_native.so" "$app/lib/"
    cp "$work/wgpu-MIT" "$app/notices/"
    printf '%s\n' '#!/bin/sh' 'set -eu' 'cd "$(dirname "$0")"' 'exec ./BloodRoom "$@"' > "$app/start.sh"
    chmod +x "$app/start.sh"
    cat > "$app/README.txt" <<EOF
Bloodbound Direct $tag for Linux $arch (experimental)
Extract the full archive and run ./start.sh in a graphical desktop session.
Built on Debian 13 with wgpu-native v29.0.1.1. Requires Wayland or X11 and Vulkan.
Check system libraries with ldd ./BloodRoom. Install DejaVu fonts, xdg-utils and ca-certificates.
Optional sign-in requires Zenity, secret-tool and a running Secret Service.
EOF
    tar --owner=0 --group=0 --numeric-owner -czf "$out/$name.tar.gz" -C "$work" "$name"
    mkdir "$work/check"
    tar xzf "$out/$name.tar.gz" -C "$work/check"
    export XDG_RUNTIME_DIR="$(mktemp -d)" HOME="$(mktemp -d)"
    BLOODBOUND_TEST=1 "$work/check/$name/start.sh" --headless-render "$work/linux.png" --frames 3
    test -s "$work/linux.png"
}

case "${1:-}" in
    mac) mac ;;
    linux) linux "${2:?missing CPU architecture}" ;;
    *) echo 'Usage: bash scripts/release.sh mac | linux {x86_64|aarch64}' >&2; exit 2 ;;
esac

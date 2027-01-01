#!/bin/bash
set -euo pipefail
work=$(mktemp -d)
export COPYFILE_DISABLE=1
fetch() {
    curl --proto '=https' --proto-redir '=https' --retry 3 -fsSL "$1" -o "$work/$2"
    if command -v sha256sum >/dev/null; then
        (cd "$work" && echo "$3  $2" | sha256sum -c -)
    else
        (cd "$work" && echo "$3  $2" | shasum -a 256 -c -)
    fi
}
if [[ $1 == build ]]; then
    BLOOD_CACHE_DIR=$(mktemp -d)
    export BLOOD_CACHE_DIR
    trap 'rm -rf "$BLOOD_CACHE_DIR"' EXIT
    mkdir "$work/toolchain" "$work/notices"
    fetch https://github.com/anomalyco/blood/releases/download/v0.0.25/blood-0.0.25-linux-x86_64.tar.gz blood.tgz \
        0c5e90877eda2a174500dbe02f37b35b0c5e771a7e60919b3eb42cb517fd7e84
    tar xzf "$work/blood.tgz" -C "$work/toolchain"
    export BLOOD="$work/toolchain/blood"
    fetch https://github.com/anomalyco/blood/archive/refs/tags/v0.0.25.tar.gz source.tgz \
        26bbe6ab2fc277aca02817b9020e592d89e1af0b32552dfbc6a0aa7e460205ca
    bash scripts/setup.sh "$work/source.tgz"
    fetch https://github.com/mstorsjo/llvm-mingw/releases/download/20261215/llvm-mingw-20261215-ucrt-ubuntu-22.04-x86_64.tar.xz mingw.tar.xz \
        7f4e94c4c3a22644d55d161c15c3c0cb4aae2373a83af87e460bb8c0af7058be
    tar xf "$work/mingw.tar.xz" -C "$work"
    export PATH="$work/llvm-mingw-20261215-ucrt-ubuntu-22.04-x86_64/bin:$PATH"
    fetch https://curl.se/ca/cacert-2026-12-03.pem ca.pem \
        e356a5219f234da64b8589947e3a6f1ed9fc0906358c8d354d804bf3c0ff2f12
    export CA_BUNDLE="$work/ca.pem"
    curl=curl-8.24.0_5-win64-mingw
    fetch "https://curl.se/windows/dl-8.24.0_5/$curl.zip" "$curl.zip" 601c5d07538d7dfe3350f4c73c6ed6a49b21a6cf2c8d072fb609fb1cb8340042
    unzip -q "$work/$curl.zip" -d "$work"
    export CURL_ROOT="$work/$curl"
    mkdir win linux
    bash scripts/package-resources.sh win
    for width in 890 1140; do
        export PANEL_WIDTH=$width PANEL_HEIGHT=620
        if [[ $width == 1140 ]]; then export PANEL_HEIGHT=800; fi
        for target in x86_64-unknown-linux-gnu x86_64-pc-windows-msvc; do
            BLOOD_TARGET=$target bash scripts/build.sh panels
            ir=".build/cross/$target/BloodPanels.ll"
            if [[ $target == *linux* ]]; then
                tar --no-xattrs -czf "linux/$width.tgz" -C "$ir" .
            else
                bash scripts/link-windows.sh "$ir"
                cp "$ir/BloodRoom.exe" "win/$width.exe"
                cp "$ir/libcurl-x64.dll" "$ir/curl-ca-bundle.crt" win/
            fi
            mv "$ir" "$work/$target-$width"
        done
    done
elif [[ $1 == linux ]]; then
    cpu=x86_64
    hash=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a
    fetch "https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-$cpu-release.zip" gpu.zip "$hash"
    unzip -q "$work/gpu.zip" -d "$work/gpu"
    mkdir linux/lib
    cp "$work/gpu/lib/libwgpu_native.so" linux/lib/
    bash scripts/package-resources.sh linux
    for width in 890 1140; do
        mkdir "$work/$width"
        tar xzf "linux/$width.tgz" -C "$work/$width"
        CC=clang-19 WGPU_ROOT="$work/gpu" bash scripts/link-linux.sh "$work/$width"
        cp "$work/$width/BloodRoom" "linux/$width"
    done
fi

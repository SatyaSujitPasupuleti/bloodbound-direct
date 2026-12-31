# Experimental Windows and Linux builds

Both platforms are experimental. Linux ARM64 passed local VM tests. Native Windows graphics and Linux x64 runtime behavior remain unverified.

The same Blood sources handle views, ranking, cover selection, caching and prefetching on all three desktops. Native services supply windowing, HTTPS, credentials and filesystem dialogs. No Python or Swift runtime is required by Direct.

## Build requirements

Use Blood 0.0.25, a matching source tarball, Bash, tar, shasum, a C toolchain and libcurl headers and libraries for the target. On Windows use a native Blood compiler from a developer shell with Git Bash, LLVM, the Windows SDK and MSVC tools. Ensure the linker can find the curl import library and the required DLLs are on PATH.

On Linux install Clang with C23 support, the development packages for Wayland or X11, xkbcommon, fontconfig, FreeType, HarfBuzz and D-Bus, plus the wgpu-native runtime supported by Blood. Install DejaVu Serif and xdg-utils. Optional account sign-in uses Zenity and secret-tool with a Secret Service provider. Windows uses Credential Manager. Both platforms accept typed file paths and support saving unsent email drafts.

From the project root, run the following with the target compiler on PATH.

```sh
bash scripts/setup.sh /path/to/blood-0.0.25.tar.gz
bash scripts/build.sh
(cd .build && ./BloodRoom)
```

Git Bash can launch the Windows executable as `./BloodRoom.exe`. Run the app from the directory containing the expanded assets and data folders. The macOS packaging script is platform-specific.

## Verification

Run `bash scripts/check-targets.sh` after setup to compile the application to intermediate code for both x86-64 targets. It checks the target triples. This step does not compile the native bridge, link a desktop executable or exercise a display driver.

For native acceptance, run the build above on each target. Resize the reading room, open and close a book, import a local catalog, and check folder selection. Run `bash scripts/verify-prefetch.sh` to verify an isolated cold start and a second launch using cached images. The ARM64 Linux guest passed the checks below. Native Windows and Linux x64 runtime behavior remain unverified.

## Local cross-builds without a remote

Run all commands from the project root after setup. The Mac host needs the Blood compiler. The Linux guest only needs Clang, LLD and the native dependencies. No Git remote, access token or cloud runner is involved.

### Windows portable test kit

The tested host used [LLVM-MinGW](https://github.com/mstorsjo/llvm-mingw/releases/tag/20261215) with UCRT, [curl for Windows](https://curl.se/windows/) 8.24.0_5 and the [Mozilla CA bundle](https://curl.se/docs/caextract.html). Verify downloaded files against their publisher checksums. Use the matching curl architecture. Put LLVM-MinGW's bin folder on PATH and set CURL_ROOT and CA_BUNDLE to absolute paths. Leave CC unset to let the script choose the target compiler.

```sh
arch=x86_64
export BLOOD_TARGET="$arch-pc-windows-msvc"
export BLOOD_CACHE_DIR="$(mktemp -d)"
for mode in "" profile prefetch test; do
    bash scripts/build.sh "$mode" || exit 1
done
for binary in BloodRoom BloodProfile BloodPrefetch BloodCheck; do
    bash scripts/link-windows.sh ".build/cross/$BLOOD_TARGET/$binary.ll" || exit 1
done
bash scripts/package-windows.sh "$arch"
```

For ARM64, use `arch=aarch64` and the ARM64 curl distribution. Extract the entire ZIP on Windows. Run `test-windows.cmd` from Command Prompt for offline checks, then `test-windows.cmd --online` for public cover prefetching. Launch the app with `start.cmd`. The unsigned kits are for local review. They load a verified CA file beside each executable. Keep it current with the curl distribution. No certificate verification bypass is used.

The x64 executable targets x86-64-v3. The graphics host needs Direct3D 12 and Shader Model 6. Wine 10 on ARM64 Debian ran the profile and network checks but its vkd3d shader compiler failed at CreateGraphicsPipelineState. Run the graphics checks on Windows before claiming native compatibility.

### Linux guest

A local ARM64 Debian 13 VM worked with 4 CPUs, 4 GiB RAM, a 12 GiB sparse disk and no host mounts. Use private SSH to transfer only the generated inputs. Use `aarch64-unknown-linux-gnu` for this guest or `x86_64-unknown-linux-gnu` for an x64 machine.

```sh
export BLOOD_TARGET=aarch64-unknown-linux-gnu
export BLOOD_CACHE_DIR="$(mktemp -d)"
for mode in "" profile prefetch test; do
    bash scripts/build.sh "$mode" || exit 1
done
```

Copy the four generated directories under `.build/cross/$BLOOD_TARGET/` into one guest workspace. Also copy `scripts/link-linux.sh`, `scripts/test-linux.sh`, `scripts/package-resources.sh`, `resources/`, `tests/sample.csv`, `tests/source.json` and the Blood JPEG fixture at `.build/blood-0.0.25/pkg/image/fixtures/jpeg/baseline.jpg`, preserving those paths. Keep original licenses and notices with local kits.

Install the Debian dependencies in the guest and unpack [wgpu-native v29.0.1.1](https://github.com/gfx-rs/wgpu-native/releases/tag/v29.0.1.1) for its CPU under `wgpu/`. In the guest workspace run

```sh
sudo apt-get install clang-19 lld-19 libcurl4-openssl-dev libwayland-dev libfreetype-dev \
  libharfbuzz-dev libfontconfig-dev libxkbcommon-dev libxcb1-dev libxcb-randr0-dev \
  libdbus-1-dev libvulkan1 mesa-vulkan-drivers fonts-dejavu-core libx11-dev
export CC=clang-19 WGPU_ROOT="$PWD/wgpu"
mkdir run || exit 1
bash scripts/package-resources.sh run || exit 1
fixture=blood-0.0.25/pkg/image/fixtures/jpeg
mkdir -p run/lib "run/$fixture"
cp ".build/$fixture/baseline.jpg" "run/$fixture/"
cp wgpu/lib/libwgpu_native.so run/lib/
for binary in BloodRoom BloodProfile BloodPrefetch BloodCheck; do
    bash scripts/link-linux.sh "$binary.ll" || exit 1
    cp "$binary.ll/BloodRoom" "run/$binary"
done
cp scripts/test-linux.sh .
bash test-linux.sh --online
(cd run && ./BloodRoom)
```

The last command needs a graphical desktop or a virtual X11 display. Without a display, the test script still renders using software Vulkan. Remove `--online` for offline checks.

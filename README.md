# Bloodbound Direct

| Reading Room | Book Details |
| :---: | :---: |
| ![The reading room with a recommendation and a shelf of book spines](https://github.com/SatyaSujitPasupuleti/bloodbound-direct/releases/download/v0.1.1/reading-room.png) | ![Pride and Prejudice with rating controls, reading lists and a Project Gutenberg download](https://github.com/SatyaSujitPasupuleti/bloodbound-direct/releases/download/v0.1.1/book-details.png) |

Choose your next book from a reading room shaped by what you already enjoy. Bring a Goodreads export, type a few favorites or pick genres. Bloodbound ranks the shelves on your computer, so you can start without creating another account.

## Find something to read

1. **Start with your taste.** Import a Goodreads CSV or enter books by hand. Leave the genres unchecked to browse across the whole collection.
2. **Explore For You.** Turn through recommendations, open a cover for details, and rate books you’ve read. Save promising titles to **My Library** or mark them **Want to Read**.
3. **Go beyond the shelf.** Search Open Library for more titles. Open a book to see available sources, look it up on Amazon or check for a Kindle Unlimited offer on macOS.
4. **Keep a copy.** When a source offers an EPUB you have permission to use, choose an edition. Set a destination in **Settings → Book Downloads**. After saving, reveal the file or prepare an email draft for Kindle.

## Get started

Build from source on [macOS](#macos-on-apple-silicon), [Windows](#windows-experimental) or [Linux](#linux-experimental). Apple Silicon Macs are the primary target. Windows and Linux are experimental.

The starter shelf includes **402 books across 11 genres**. You can browse it offline. Online searches, remote covers and downloads require a connection. To add a source, open **Extensions** and choose **Browse catalog**, **Import JSON…** or **Import GitHub…**. Review the host before enabling it. Account sources are optional.

## How it performed

| Local measurement | Result |
| --- | ---: |
| Reading room render with an empty artwork cache | 456 ms |
| Reading room render with a warm artwork cache | 219 ms |
| Packaged Mac app, sum of file sizes | 5.23 MB |
| Production source written in Blood, by bytes | 79.44% |

The render times and bundle size were measured on revision `844174c` on an Apple M1 Pro running macOS 27.0.1 with Blood 0.0.25. Each time is the median of five offline runs from process launch through three headless frames and PNG export at 1140 × 800 points at 2×. All ten images matched byte for byte. Interactive startup, network searches and downloads can take different amounts of time. [Reproduce the measurements](CONTRIBUTING.md#reproduce-the-reading-room-benchmark).

## Privacy and troubleshooting

Your shelves and ratings stay in a local profile. Search terms go to Open Library during online search. Cover providers receive image requests. Only sign in to sources whose hosts you trust.

On macOS, choose **Check Kindle Unlimited** in book details to send the title and author to Amazon US in a nonpersistent WebKit session. Direct checks the edition before looking for a visible subscription offer. Unconfirmed results can mean the page was unavailable, the edition did not match, or the offer was absent. Availability can vary by account and region. **Amazon** opens the verified edition or searches the Kindle Store in your browser. Windows and Linux support the browser link only.

Download and Kindle checks write a private local log at `~/.bloodbound-room.tsv.diagnostics.log` (under `%LOCALAPPDATA%` on Windows). It records monotonic time, outcome, ZIP errors and byte counts. It excludes book titles, URLs, response bodies and credentials. The first logged event of a new session replaces the previous log. The log resets after about 12 KB. You can delete it while Direct is closed.

## Build from source

Run these commands in Bash from the Direct repository root. Install the prerequisites for your platform below, plus Git, Bash, `tar` and `shasum`. You need both the [Blood 0.0.25 compiler](https://github.com/anomalyco/blood/releases/tag/v0.0.25) for your host and the [matching source archive](https://github.com/anomalyco/blood/archive/refs/tags/v0.0.25.tar.gz). Put `blood` on your PATH or set `BLOOD` to the compiler’s absolute path.

**Run setup once on each platform.** Adjust the archive path if needed. Setup verifies the archive for license notices and a JPEG test fixture. The first run needs GitHub access to fetch the Blood packages pinned in `package.lock`. Later builds run frozen from the local cache. Rerun setup after a lockfile change or if you clear the package cache.

```bash
bash scripts/setup.sh "$HOME/Downloads/blood-0.0.25.tar.gz"
```

### macOS on Apple Silicon

Use macOS 15 or later with Xcode Command Line Tools and libcurl headers. If needed, run `xcode-select --install` and complete the installation before setup. Build and open the locally signed app.

```bash
bash scripts/build.sh
bash scripts/package.sh
open ".build/Bloodbound Direct.app"
```

For a quick run without packaging, use `(cd .build && ./BloodRoom)` after building.

### Windows (experimental)

Use Git Bash from a Visual Studio developer environment with LLVM, MSVC tools and the Windows SDK. For a native build, install a Windows Blood compiler and matching libcurl development files. Make the headers and import library available to the toolchain and put the curl DLL directory on PATH. Graphics require Direct3D 12 and Shader Model 6. After setup, run in Git Bash.

```bash
bash scripts/build.sh
(cd .build && ./BloodRoom.exe)
```

Building from a Mac? Follow the [Windows portable test kit guide](docs/desktop.md#windows-portable-test-kit), extract the whole ZIP on Windows and run `start.cmd`. Native Windows graphics remain unverified.

### Linux (experimental)

Use a native Linux Blood compiler, Clang with C23 support, Vulkan and a Wayland or X11 desktop. On Debian with Clang 19 available, install the dependencies below.

```bash
sudo apt-get install clang-19 lld-19 libcurl4-openssl-dev libwayland-dev \
  libx11-dev libxcb1-dev libxcb-randr0-dev libxkbcommon-dev libdbus-1-dev \
  libfontconfig-dev libfreetype-dev libharfbuzz-dev fonts-dejavu-core \
  libvulkan1 mesa-vulkan-drivers xdg-utils libdigest-sha-perl
```

Install the [wgpu-native v29.0.1.1](https://github.com/gfx-rs/wgpu-native/releases/tag/v29.0.1.1) headers for your CPU under `/usr/local/include` and `libwgpu_native.so` under `/usr/local/lib`. After setup, run these commands in a desktop terminal.

```bash
BLOOD_CC=clang-19 bash scripts/build.sh
(cd .build && ./BloodRoom)
```

Optional account sign-in uses Zenity, `secret-tool` and a Secret Service provider. The [Linux VM guide](docs/desktop.md#linux-guest) covers cross-building from a Mac. Linux ARM64 has been tested in a VM. Native Linux x64 remains unverified.

Keep the unpackaged executable in `.build` and launch it from there so it can find the catalog. See [testing and packaging](CONTRIBUTING.md#test-and-package) for the Mac regression suite.

## Project guides

[Contributing and testing](CONTRIBUTING.md) · [Planned features](goals.md) · [Security](SECURITY.md) · [Architecture](docs/architecture.md)

## License

[MIT](LICENSE) covers original project work. Blood and its dependencies retain their own notices. Third-party books, metadata and cover artwork remain subject to their respective terms.

### Find downloaded books

Open **My Library → Downloaded** to see books saved on this computer, including books you haven’t marked as read. Select **Details & editions** to see each copy and its location. Changing the download folder leaves earlier copies in place.

For an older download, find its title, open the details and choose **Locate EPUB**. If a file has moved, choose **Reconnect** next to its missing entry. Direct stores these paths locally in your profile. Back it up before downgrading because earlier versions cannot read profiles with linked copies.

Choose **Open book** in My Library to read a local EPUB in your system reader. If several copies are linked, pick one in book details. **Show saved file** opens its location separately. Direct checks the file locally and never downloads a replacement automatically.

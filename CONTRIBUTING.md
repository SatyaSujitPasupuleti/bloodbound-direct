# Contributing to Bloodbound Direct

Keep recommendation, storage and interaction logic in Blood. Use native bindings for platform services. Start with [architecture](docs/architecture.md), [review criteria](REVIEW.md), [security](SECURITY.md) and the [agent instructions](AGENTS.md). Keep profiles, real credentials and downloaded books out of fixtures.

## Platform builds

See [shared setup](README.md#build-from-source) and the experimental [Windows](README.md#windows-experimental) and [Linux](README.md#linux-experimental) build instructions. For cross-compilation and native test coverage, see the [desktop guide](docs/desktop.md).

## Blood packages

`workspace.blood` pins the compiler. `src/package.blood` declares the four direct packages and limits UI callbacks. Commit those manifests and the generated `package.lock` together. Keep downloaded sources in the user cache outside Git (`~/.cache/bloodbound/packages` by default on macOS and Linux, `%LOCALAPPDATA%/Bloodbound/packages` on Windows) or set `BLOOD_PKG_CACHE` to an absolute directory outside the checkout.

Setup runs `blood pkg fetch` in a temporary workspace, checks the lockfile is unchanged and verifies the cache offline. Builds use `--frozen`. Run `bash tests/packages.sh` after setup to test missing packages and tampered hashes. On older Apple Clang versions the build expands Metal shader directives only in an exported copy of the native sources.

For an intentional dependency change, edit the manifests and run these commands from the repository root in Bash with the matching compiler installed.

```bash
. scripts/packages.sh
"${BLOOD:-blood}" pkg lock
git diff -- src/package.blood workspace.blood package.lock
```

Check the source URLs, commits, hashes and native permissions before rerunning setup and the offline audit. A compiler upgrade also requires reviewing the archive checksums, release tooling and platform bindings.

## Build on Apple Silicon

Use macOS 15 or later, Xcode command line tools, libcurl headers and the [Blood 0.0.25 compiler and source](https://github.com/anomalyco/blood/releases/tag/v0.0.25). Put the compiler on PATH as `blood` or set `BLOOD` to its absolute path. Download the source tarball separately. Setup verifies its SHA-256 and extracts only the JPEG test fixture and notices. Git and GitHub access are needed on a cold cache.

```sh
bash scripts/setup.sh /path/to/blood-0.0.25.tar.gz
bash scripts/build.sh
(cd .build && ./BloodRoom)
```

Run commands from the project root. The executable looks for assets in its working directory. Build one target at a time. See [Windows and Linux](docs/desktop.md) for build requirements and the limits of cross-target checks.

## Test and package

```sh
bash scripts/verify.sh
bash scripts/package.sh
open ".build/Bloodbound Direct.app"
```

Verification builds the app and exercises isolated profiles, optional adapter mocks, source validation, downloads, mail drafts and rendered interactions. Offline UI tests use synthetic jackets and a Blood JPEG fixture. The app loads cover art from public providers when needed. The first display can take longer on a cold start.

Packaging uses local ad hoc signing. App binaries, dependencies and screenshots stay under `.build/`. The compiler cache lives outside the checkout. Keep generated files out of shared archives.

## Cover prefetching

[Blood cover logic](src/covers.blood) gives the selected book priority and prefetches other visible books one at a time. The first 13 starter jackets can survive a restart. Search result images stay in memory. The native host handles HTTPS through libcurl.

Run `bash scripts/verify-prefetch.sh` to fetch two public covers in an isolated cache and verify that a second process uses zero transfers. This network test is separate from offline verification.

## Where to start

| Directory | Contents |
| --- | --- |
| [src](src/) | Blood application, ranking, views and platform bridges |
| [resources](resources/) | Book metadata, extension catalog and artwork notes |
| [tests](tests/) | Fixtures, offline regression tests and opt-in network checks |
| [scripts](scripts/) | Setup, compilation, verification and packaging |
| [Architecture](docs/architecture.md) | Profile storage, network behavior and manual checks |

The extension catalog is a reviewed snapshot from the separate bloodbound-extensions project. Import a local file or a public GitHub repository from Extensions. Imported sources start disabled.

## Blood usage

Run `python3 -I -B ci/eval.py` from the repository root to compare the staged tree with HEAD. The audit runs this report automatically. The GitHub pull request policy job compares the proposed head with its merge base.

The report measures bytes in recognized source files, including comments. Production covers app or adapter sources and excludes test harnesses. All code adds tests, build scripts and CI tools. JSON catalogs, data, documentation and ignored build products are excluded. The percentage is informational and has no minimum threshold.

## Reproduce the reading room benchmark

Build the standard target on Apple Silicon. Run this from the repository root. Each pair starts a new process twice with the same temporary artwork directory. The first run generates artwork and the second reuses it. The timer includes process launch, three headless frames, PNG output and exit. Test mode uses offline fixtures. Temporary files are removed after the run.

```sh
(cd .build && python3 - <<'PYTHON'
from pathlib import Path
import os, statistics, subprocess, tempfile, time
samples = {"empty": [], "warm": []}
reference = None
with tempfile.TemporaryDirectory() as temp:
    image = Path(temp) / "room.png"
    for pair in range(5):
        cache = Path(temp) / str(pair)
        cache.mkdir()
        env = dict(os.environ, BLOODBOUND_TEST="1", BLOODBOUND_ART_TEST=str(cache))
        for times in samples.values():
            start = time.perf_counter()
            subprocess.run(["./BloodRoom", "--headless-render", str(image), "--frames", "3"],
                           env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=True)
            times.append(round(1000 * (time.perf_counter() - start)))
            if reference is None:
                reference = image.read_bytes()
            assert image.read_bytes() == reference
        assert (cache / "room-v1/felt.rgba").exists()
for state, times in samples.items():
    print(state, times, "median ms", statistics.median(times))
PYTHON
)
```

## Submit a change

Include the problem, the expected behavior, a failing regression case and the results after your fix. For UI work include compact and regular window evidence. For source changes, review [the adapter contract](docs/account-adapters.md) and test both the standard app and the affected integration with synthetic data.

After reviewing and staging the intended files, run `python3 -I ci/pre_pr.py --audit` on Apple Silicon. This includes the offline suite, WebKit fixtures and cross-target IR checks. Use the contributor identity policy in [AGENTS.md](AGENTS.md). Follow its full pre-PR procedure before creating a PR. An index audit alone does not clear a PR.

## Draft desktop releases

[Draft desktop release](.github/workflows/release.yml) runs when GitHub receives a new version tag such as `v0.1.0`, `v0.1.0-beta.1` or `v0.1.0-rc.1`. Creating a tag locally does not trigger it. Use a reviewed commit containing the workflow. Pushing the tag exposes the tagged history even while the release is a draft. Obtain publication approval before pushing.

The workflow requires GitHub-hosted Apple Silicon, Linux x64 and Linux ARM64 runners. It uses the repository token and needs no personal access token. Only the final job requests `contents: write`. Limit who can create or change version tags using repository rulesets.

1. Run `bash tests/release.sh` from the root with Ruby and Bash to check tag validation, asset selection and draft creation offline. The test substitutes a fake GitHub CLI.
2. After approval, push the reviewed version tag. Watch **Actions → Draft desktop release**. The Mac job runs the offline verification suite and builds the Mac and Windows ZIPs. Linux jobs link on Debian 13 and render the unpacked app using software Vulkan.
3. Open **Releases** and review the draft. Expect a macOS Apple Silicon ZIP, experimental Windows x64 and ARM64 ZIPs, experimental Linux x64 and ARM64 tarballs, and `SHA256SUMS`. Download all six files together and run `shasum -a 256 -c SHA256SUMS` on macOS or `sha256sum -c SHA256SUMS` on Linux.
4. Check signing, third-party notices, installation and native graphics before publication. The Mac build uses ad hoc signing without notarization. Windows builds are unsigned and cross-compiled. Keep Windows and Linux labeled experimental. Set the prerelease checkbox for previews when reviewing the draft.

The workflow has no publish step. A missing package or changed tag stops draft creation. If an upload fails, check for a partially populated draft before retrying. The workflow does not delete or overwrite an existing release.

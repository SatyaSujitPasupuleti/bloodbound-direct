# Direct architecture

Start with [setup and verification](../CONTRIBUTING.md). The window loop lives in `src/main.blood`. It applies actions to the library, then synchronizes visible rows and textures in `src/model.blood`. Pages and overlays live in `pages.blood` and `views.blood`. The library owns profile serialization, search and shelf state. Ranking lives in `ranking.blood`.

Blood validates and replaces profiles. The native bridge provides locking, platform file operations and libcurl transport. No child service is started. The profile lives at `~/.bloodbound-room.tsv` or under LOCALAPPDATA on Windows. Verification uses an isolated temporary home.

A malformed profile opens in recovery mode. Keep a backup before repairing it. Each session retains the original file contents. Saves take an exclusive lock on the adjacent `.bloodbound-room.tsv.lock`, compare the file with that snapshot and replace it only if unchanged. The empty lock file stays in place across saves. The OS releases the lock when the handle closes. On conflict, reopen the app and retry the unsaved edit.

## Live catalog

Local matches are immediate. In Search, terms of 3 to 1024 UTF-8 bytes are sent to Open Library after 650 ms without a change. Replacing the query cancels the previous transfer. Up to 12 works are merged by work ID or title and author. Blood decodes JSON, maps subjects to the existing genres and decodes cover JPEGs. Missing jackets are requested from Open Library or Gutenberg. Cover redirects are restricted to HTTPS on archive.org and its subdomains. The selected jacket has priority when starting a batch. The 40-entry memory cache includes failed requests. Cold loads use a background lane and a separate selected-cover lane. Saved work metadata persists across restarts. Artwork may need to be fetched again.

Use BLOODBOUND_TEST=1 for a network-free temporary preview. The regular verification script uses isolated profiles. To exercise public endpoints explicitly, run the following from bloodbound-ui on the Mac.

```sh
bash scripts/build.sh live
(cd .build && HOME="$(mktemp -d)" ./BloodLive)
bash scripts/build.sh preview
(cd .build && HOME="$(mktemp -d)" ./BloodPreview --headless-render "$PWD/search.png" --frames 3)
```

The live check depends on The Martian remaining the first work and on public network access. It also checks the Gutenberg cover for Pride and Prejudice. The preview captures the first loaded jacket. See the [desktop build guide](desktop.md) for platform coverage.

## Extensions and book downloads

The Direct target supports the standard app's built-in Gutenberg source and version 1 JSON providers. Open Extensions → Browse catalog, inspect the host, choose Install and turn the source on under Installed. Import JSON accepts a standalone manifest or a local repository catalog. Import GitHub accepts a public HTTPS repository URL, a GitHub blob link to catalog.json or the corresponding raw.githubusercontent.com URL. Repository URLs resolve to the root catalog.json on HEAD. For file links use a single-segment ref. Requests are anonymous, bounded to 512,000 bytes and never follow redirects. Close the import sheet to cancel. A catalog replaces the active list only after all its entries pass validation. Restore starter returns to the bundled list. Neither action updates or removes installed sources. Repeat the import to refresh the catalog. Panels 55 and 56 exercise the starter list and GitHub form. Manifests are data only and never install native code.

Blood validates manifest fields, HTTPS links on the declared host, book IDs and duplicate source names. Imported providers start disabled. Only the selected source's Download EPUB or Search catalog button initiates a provider action. Ordinary catalog search and cover loading work separately. A matching record uses the direct EPUB link first. Otherwise the catalog action opens a browser query for title and author. Redirects are refused for EPUB transfers. The app limits imported catalogs to 512,000 bytes and 40 entries, installed manifests to 2 MB total, the entire local profile to 4 MB and downloads to 64 MB. It validates the ZIP structure, EPUB mimetype and container before saving. It never extracts the archive.

Choose a folder at setup or in Settings. On macOS, Ask each time and missing folders use a native save panel. Automatic saves use an exclusive temporary file and a numbered destination on collision. This requires a folder on a filesystem supporting hard links on Unix. Changing or resetting this preference leaves existing files in place. Closing Book details cancels a pending transfer. A successful download offers Show saved file and Email to Kindle. Save the Kindle address in Settings first. The macOS composer opens a draft for the user to review and send. It requires an available mail client and a file smaller than 35 MB. Web upload opens Amazon in the browser.

The portable logic lives in src/extensions.blood and downloads.blood. Native panels and Mail composition use a small Objective-C bridge on macOS. Other platforms use typed paths for imports and folder selection. Without a writable folder they prompt for one before download. The external browser, file manager and libcurl bindings still need native Windows and Linux validation.

### Verification

Run bash scripts/verify.sh for isolated profile, source validation, shelf and compact-window tests. It renders panels 1 through 8 for Settings, Extensions, matching EPUB, setup, a simulated successful save, account management, edition selection and third-party file confirmation. Run bash scripts/verify-download.sh separately for a public Gutenberg transfer. It cancels the first request, saves Pride and Prejudice with an existing title in an isolated folder, checks the original contents, tests ZIP integrity and checks for leftover files. It does not use accounts.

The macOS dialog smoke test opens and cancels each native panel. It does not operate Mail.

```sh
clang -fobjc-arc -framework AppKit -framework UniformTypeIdentifiers src/panels.m tests/test-panels.m -o .build/BloodPanelSmoke
./.build/BloodPanelSmoke
```

## Optional account sources

The standalone build has no account provider. The [account adapter contract](account-adapters.md) describes how to add one to a build. Only installed adapters appear under Installed. Sign-in, session unlock and edition searches require a user action. Local adapters are labeled separately from JSON entries and cannot be supplied or updated by a remote catalog.

## Kindle drafts

In Settings save a Send to Kindle address. Compose email opens the native composer on macOS after you choose an EPUB. Email to Kindle also appears after a successful download. The sender must be approved in your Amazon account. The app never sends a message automatically.

Save .eml generates a local unsent MIME message beside the selected EPUB. On other platforms composition uses this file workflow and asks for the EPUB path. Review the sender, recipient and attachment in a mail client that supports editing .eml drafts. Numbered names preserve earlier drafts. The draft includes the entire book and recipient, so save it only in a private location. Direct rejects invalid EPUBs and files of 35 MB or more.

The profile target substitutes tests/mock-account.h for the production account transport. It runs scripted discovery, session, search and file-link responses, including external-host cancellation. tests/test-account.c checks request construction with dummy credentials and never drives the network loop. tests/test-mail.m substitutes a capture object for the sharing service. scripts/check-mail.sh verifies a decoded MIME attachment against its input. It accepts an optional path to a local test EPUB. None of these tests establish that a live account, Keychain permission prompt, configured Mail client or Kindle delivery service works.

### Reading room bindings

The room uses one Blood renderer in every checkout. `src/binding.blood` uses the catalog ID to choose the leather color, foil panel and printer’s device. The host font binding provides grayscale glyph coverage. Blood lays out, rotates and embosses the title. macOS and Windows use Georgia and Linux uses DejaVu Serif. Native text rendering can vary across systems. The compact 136 × 268 textures are selected below 690 points. The regular textures measure 160 × 396. Blood draws the brass bookends and handles selection, highlights, and lift. The featured book uses the upright cover and a separate projection in `src/hardback.blood`.

### Cover reuse

The reading room prepares the flat and angled images from one source buffer. The selected flat texture survives the transition into details, and search and shelf rows share it with the inspector. A selection change can adopt an existing visible thumbnail. Missing covers are retried on later online events without throwing away successful neighbors. Panel 51 exercises the JPEG path with a local fixture and checks that the first details frame uses the same texture. This does not eliminate network latency for uncached covers.

The reading room warms missing public catalog jackets on the visible rail, starting with the next book. Bundled art is skipped. Pending selections reserve the cover space until the image arrives. Only a missing ID or a failed request uses the cloth fallback. Panel 52 simulates a pending click, 53 delivers its JPEG, and 54 selects the same book with the JPEG already cached. These fixtures use a local file and never contact a provider.


### Local jacket cache

The first 13 public starter records are eligible for disk caching, matching the old bundled set. The app only requests visible books as needed. The cache never stores a title, account token or reading state. Files have numeric provider IDs and a provider prefix. JPEGs must decode within the 1,200,000 pixel and 1,100,000 byte limits. Writes use atomic replacement. Unwritable locations fall back to the session cache.

| Platform | Directory |
| --- | --- |
| macOS | `~/Library/Caches/Bloodbound-Covers` |
| Windows | `%LOCALAPPDATA%/Bloodbound-Covers` |
| Linux | `$XDG_CACHE_HOME/Bloodbound-Covers` or `~/.cache/Bloodbound-Covers` |

To refresh stale images, quit the app and remove the cover cache directory. The library profile lives separately.

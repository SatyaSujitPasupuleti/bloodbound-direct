# Account adapters

## Install without compiling

Paste a public repository URL in **Extensions → Import GitHub…**, then choose **Import account sources**. This fetches a single root `accounts.json` from the default branch. A GitHub file link with a commit SHA pins that revision. Import JSON accepts the same file offline. See the [synthetic example](../tests/accounts.json).

Check the repository and listed hosts before you install. Account sources start disabled. **Account… → Sign in** checks the configured hosts anonymously, then asks for credentials for the selected host. Verify that exact address independently before continuing. A repository author can choose any display name. The saved session is bound to the source ID, origin and complete ordered configuration, including the selected host list. No session is read when browsing books. A file on another host requires confirmation and downloads without session cookies.

Reimport the same GitHub URL to check for changes. **Update & disable** clears the old session and requires sign-in again. Changing repositories, pinned URLs or names requires removal and a new installation. Local file updates also require removal. Removal clears the saved runtime session. On Linux, if the optional secret-tool executable is absent, removal and updates clear memory and warn that a stored session may remain. If an available credential store refuses deletion, the operation stops. Compiled adapters use independent storage.

The fixed `form-cookie-editions-v1` protocol supports one to three space-separated hosts, form login, a numeric user ID and token in cookies, JSON results and an EPUB link. All fields in the example are required. Path strings are origin-relative. Form strings are static URL-encoded parameters. The host supplies credentials and the encoded search query. The selected numeric ID and hash are inserted between the file prefix and suffix. No script, custom headers or dynamic host discovery from response data are supported.

Run `bash scripts/check-runtime.sh` for the offline integration test. An optional absolute argument selects a compatible single-source fixture with the same field layout. The test never contacts the provider.

## Optional compiled adapters

Use compiled adapters only for protocols that the runtime cannot express. Each installed account has independent settings.

## Building

Start with the [normal toolchain setup](../README.md). Review the adapter first, including all native bindings and fixtures. A compiled adapter runs with the app's full permissions.

```sh
export BLOODBOUND_ADAPTER=/absolute/path/to/reviewed/adapter
bash scripts/build.sh
bash scripts/package.sh
```

For several sources, use a colon-separated list of reviewed absolute paths. Use POSIX paths in MSYS. Set only one of the two variables.

```sh
unset BLOODBOUND_ADAPTER
export BLOODBOUND_ADAPTERS="/path/to/first:/path/to/second"
bash scripts/verify.sh
bash scripts/build.sh
bash scripts/package.sh
```

Select **Extensions → Browse catalog → Install** for the local adapter, then open **Installed → Account…**. It starts disabled. Remove hides the adapter and keeps saved credentials. Disconnect first to delete them. To exclude its code, unset the environment variable, rebuild and repackage. GitHub imports cannot select a native adapter.

## Interface version 1

Place the following files together. The build copies a fixed list into the generated Blood package. It never runs an adapter setup script.

| File | Contract |
| --- | --- |
| interface.txt | A single line containing `bloodbound-account-v1` |
| adapter.blood | Implement the hooks in [the default adapter](../src/adapter.blood) in namespace room. Declare the ID as a one-line literal such as `fn adapter_id() -> str { "example-archive" }`. Use 1–64 ASCII letters, digits or hyphens and a distinct display name. |
| editions.blood | Parse and rank offers. Each row starts with an opaque ID, label, format, year and language. |
| account.h | Implement account_action and account_read using the [stub signatures](../src/account.h). Use only fixed, reviewed HTTPS origins. |
| account_platform.h and account.m | Optional platform bindings. Compiled sources may use Direct’s shared secure prompt and scoped storage instead. |

The [host](../src/accounts.blood) owns installation, enablement, list dismissal and the account UI. The [adapter](../src/adapter.blood) receives actions through adapter_action. Navigation actions 1, 20 and 22 cancel and clear transient work. Action 13 unloads secrets from memory. Actions 40–42 mean sign in, unlock and disconnect. Actions 43–48 mean find, change language filter, select offer by index, approve external host, decline and cancel. Set a nonzero phase while a request is pending. The host calls adapter_poll while active. Increment db.rev when results change. Return an empty host when signed out.

Hooks that read the profile or persist changes need `std.sys.Fs` alongside `LibraryHost`. The build also accepts the earlier v1 hook signature.

Native operations 50–59 are reserved for account transport. Only user actions may initiate authentication, unlock or search. Keep credentials and transient responses out of the profile. Validate offers against the selected book. Obtain confirmation before external transfers and use the separate cookie-free download transport. The host stores only adapter ID, enabled state and language preference. It preserves unavailable adapters' settings across saves.

## Provider isolation

The build assigns slots in list order and qualifies each adapter's five public Blood hooks and native entry points. Prefix private Blood functions, C globals, helpers and Objective-C classes with a provider-specific name. Use a unique credential storage key. Keep the adapter ID stable across upgrades. Profile preferences are restored by ID, even when load order changes or an adapter is temporarily missing.

One provider owns the active request, edition list and file confirmation at a time. Return to sources before starting a different search. Native operation 76 selects the transport before the host calls an adapter. Adapters use operations 50–59 only. Do not change the selection or retain callback state after cancellation.

## Verification

Run `bash scripts/verify.sh` and `bash scripts/check-targets.sh` both with and without the adapter. Supply tests/profile.blood defining adapter_tests(), tests/mock-account.h providing offline account calls and a fake_calls counter, and tests/test-account.c for the native preflight. Exercise installation, disabled behavior, explicit unlock, cancellation, wrong editions, external approval, removal and restart with synthetic profiles.

# Reading room resources

The first 11 lines of `catalog.tsv` define genres. The next 402 rows contain the starter catalog. The bundled `catalog.json` matches the extensions repository. Verification checks this when the two projects are adjacent.

## Local artwork

[Blood draws the bindings and materials](../src/binding.blood) offline. The first launch generates felt, paper, walnut and the visible spines. Further spines render as needed. Only starter catalog bindings persist. The cache lives in `room-v1` under the [platform cover cache](../docs/architecture.md). It can be deleted while the app is closed. Missing or incorrectly sized files regenerate automatically. Bump the cache version in the app and tests after changing artwork or catalog titles.

The macOS packager runs [the Blood icon renderer](../scripts/icon.blood) and uses the platform PNG and ICNS encoders. Generated files stay in `.build/`. Keep the artwork cache, packaged apps and screenshots out of Git.

# Building Mediafold

> The Xcode target, scheme, and Swift module are all named `Mediafold`; the user-facing app name is **Mediafold** and the bundle ID is `com.teziovsky.mediafold`.

The app lives in `apps/mac`: the Xcode project, the Swift package used for tests, and the scripts. Run the `pnpm` commands below from the repository root; the paths they print are inside `apps/mac`.

## Requirements

- macOS 26+
- Xcode 26+ (Swift 6 language mode)
- [pnpm](https://pnpm.io) 11 for the scripts in the root `package.json` (`npm run …` is rejected by its `devEngines` check)

## Interface strings

The interface is in English and Polish. Every string lives in one String Catalog, `apps/mac/Mediafold/Localization/Localizable.xcstrings`. The catalog is read by the app and, through the Swift package, by the tests.

| Command | Description |
|---------|-------------|
| `pnpm run strings:sync` | Debug build, then add the strings found in the code to the catalog and mark the ones no longer used as stale. Translate new keys into Polish afterwards. |
| `pnpm run strings:check` | Delete `apps/mac/build/DerivedData`, build and sync again, and fail if that would change the catalog (a string missing from it, or a stale key). Takes a full build. The catalog is always put back as it was, so a failure leaves the tree untouched: run `strings:sync`, translate the new keys, and commit. |

Rules for new text are in `AGENTS.md`.

## SwiftLint

Style and conventions are enforced with [SwiftLint](https://realm.github.io/SwiftLint/). Configuration lives in [`.swiftlint.yml`](.swiftlint.yml).

| Command | Description |
|---------|-------------|
| `pnpm run lint` | Lint `apps/mac/Mediafold/` and `apps/mac/Tests/` |
| `pnpm run lint:fix` | Auto-fix correctable issues, then lint again |

SwiftLint also runs during **Xcode** builds (Run Script phase after compile) and **SPM** builds via the [SwiftLintPlugins](https://github.com/SimplyDanny/SwiftLintPlugins) build-tool plugin (version **0.63.3**). The Xcode script uses the package’s bundled `swiftlint` binary when available, otherwise Homebrew’s.

For CI / unattended `xcodebuild`, pass `-skipPackagePluginValidation` when using the SPM plugin.

## Build & run

### Xcode

```bash
pnpm run open
```

Select the **Mediafold** scheme and press **Run** (⌘R).

### pnpm scripts (Xcode — full `.app` bundle)

| Script | Description |
|--------|-------------|
| `pnpm run clean` | Remove `build/`, `dist/`, and run `xcodebuild clean` |
| `pnpm run build` | Debug build → `build/DerivedData/Build/Products/Debug/Mediafold.app` |
| `pnpm run clean:build` | Clean, then debug build |
| `pnpm run run` | Debug build and launch the app |
| `pnpm run build:production` | Release build (optimized) |
| `pnpm run release` | Signed, notarized release: `dist/Mediafold-<version>.zip`, `dist/appcast.xml` and the Homebrew cask `dist/mediafold.rb` (see Updates and releases) |
| `pnpm run install:app` | Release build and install to `/Applications/Mediafold.app` |
| `pnpm run install:open` | Same as `install:app`, then launch the app |

```bash
pnpm run run
pnpm run install:app
```

### Swift Package Manager (compile only)

This repo includes a [`Package.swift`](Package.swift) so you can compile from the CLI:

```bash
pnpm run swift:build   # swift build --package-path apps/mac
pnpm run swift:clean   # swift package clean
```

SPM builds a bare executable in `.build/debug/` — **not** a signed `.app` with icons and Photos entitlements. To run the real app, use **`pnpm run run`** or Xcode (⌘R).

Set your development team in Xcode for signed release builds outside this repo (scripts use `CODE_SIGNING_ALLOWED=NO` for local CLI builds).

## App identity

- **Bundle ID:** `com.teziovsky.mediafold`
- **Former name:** Teziovsky Utilities (`com.teziovsky.utilities`). On its first launch Mediafold copies that app's settings once (`FormerNameMigration`); the former app keeps its own and still works. Names the user never changed keep the former defaults (`_zgrane` for albums, `_Filmy` for videos), because their albums and folders already use them; new installs get English names. macOS asks for Photos access again, and if a saved folder no longer opens, choose it again in Settings → External Drive. Mediafold tags files with `com.teziovsky.mediafold.*` extended attributes and still reads the `com.teziovsky.utilities.*` ones on files the former app converted or exported.
- **Icons:** `Mediafold/Assets.xcassets/AppIcon.appiconset` (also copied under `Mediafold/Resources/AppIcon/`)

## Updates and releases

How released copies update is described in the [main README](../../README.md#updates).

- Only `apps/mac/scripts/release.sh` gives a build its feed (`https://mediafold.jakubsoboczynski.pl/appcast.xml`) and the public key updates must be signed with (`UPDATE_FEED_URL` and `UPDATE_PUBLIC_KEY` in `Info.plist`); every other build leaves them empty and never updates.
- The build number equals the version (`MARKETING_VERSION`), so there is one number to raise.
- To release: raise `MARKETING_VERSION`, write `apps/mac/release-notes/<version>.md`, run `pnpm run release`, publish the zip as GitHub release `v<version>`, commit `apps/mac/dist/mediafold.rb` to `Casks/` in [homebrew-tap](https://github.com/teziovsky/homebrew-tap), then copy `apps/mac/dist/appcast.xml` to `apps/landing/public/appcast.xml`, set the version and the cask (`teziovsky/tap/mediafold`) in `apps/landing/src/release.ts`, which shows the download button and the Homebrew command, before the first release also uncomment how to install it in the main README, and run `pnpm landing:test` and `pnpm landing:deploy` (it stops if the zip can't be downloaded yet). The top of `apps/mac/scripts/release.sh` lists the one-time setup (Developer ID certificate, notary login, update signing key).
- The app is not sandboxed: it is distributed with Developer ID and notarized, outside the Mac App Store.

## Notes

The previous Raycast extension prototype was removed. This SwiftUI app uses PhotoKit directly for better performance on large holiday albums.

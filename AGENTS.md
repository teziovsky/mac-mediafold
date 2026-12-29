# AGENTS.md

## Repository layout

- `apps/mac`: the app. Xcode project `Mediafold.xcodeproj`, the Swift package used by `swift test`
  (`Package.swift`), sources in `Mediafold/`, tests in `Tests/`, scripts in `scripts/`, build docs in `README.md`.
- `apps/landing`: the website, https://mediafold.jakubsoboczynski.pl (Astro, static). Every word is in `src/i18n/`, in
  English and Polish; the demo is `src/components/Demo.astro` and `src/scripts/demo.ts`. Every claim on it must be true in
  the root `README.md`, so a change to a feature changes both. `src/release.ts` decides whether the page offers a download.
  Run `pnpm landing:test` before `pnpm landing:deploy` (deploying needs the owner's approval).
- Root: `package.json` with every command (run `pnpm` from the root), the product `README.md`, `LICENSE`.
  Paths below are relative to `apps/mac` unless they start with `apps/` or name a root file.

## Project conventions (all agents)

Follow these rules when changing the app. They keep the three workflows (Export iCloud
Photos, Organize Local Media, Move to External Drive) behaving the same way.

### Keyboard shortcuts and commands

- **One shortcut set for the whole app.** Shortcuts are menu items in
  `MediafoldCommands` (`Mediafold/App/MediafoldApp.swift`) that
  call `appState.run(.command)` (exceptions below). Menu items stay **enabled**; never
  use `.disabled` to block a shortcut.
- **Never ignore a key silently.** `AppState.decision(for:)` (`App/AppCommands.swift`)
  returns `.perform` or `.notice("…")`. When a command can't run, the banner says why and
  what to do instead (point to the Cancel button or another shortcut), e.g. "Scanning is
  in progress. Use Cancel, or wait until it finishes."
- **Adding a command:** add an `AppCommand` case, its decision in `decision(for:)`, its
  action in `perform(_:)`, a menu item, and tests in
  `Tests/MediafoldTests/AppCommandTests.swift`. A command that exists in only one
  workflow must explain itself in the others ("… is only available in …").
- **Shared commands work in every workflow** (or explain why not): ⇧⌘H Home, ⌘[ / Esc
  Back, ⌘O Open folder, ⇧⌘R Reveal in Finder, ⌘R Refresh,
  ↩ the step's primary action. The sidebar toggles with **⌘S** (owner's choice, not
  the macOS-standard ⌃⌘S).
- **One owner per key.** Don't put `.keyboardShortcut` on toolbar or view buttons that
  duplicate a menu item; toolbar buttons call `appState.run(...)` and mention the key in
  `.help("… (⇧⌘H)")`. Allowed exceptions:
  - window-scoped keys in `Views/MainWindowKeyboardShortcuts.swift` (Esc, the ⌘= alias,
    ⌘↑/⌘↓ bound only while Export iCloud Photos is open);
  - `.defaultAction` on a step's primary button, and `.cancelAction` inside dialogs;
  - `onKeyPress` for in-view navigation (grid arrows, Space for Quick Look, arrows and typing a name in the
    sidebar's album list).
- **Don't take keys away from text fields.** Never make ⌘↑/⌘↓/⌘←/⌘→ or other
  text-editing keys menu shortcuts; bind them in a window that has no text fields.
- **Esc and Back only navigate.** They never cancel running work and never change files.
  While work runs they show the "busy" banner, so add every new long-running operation to
  `busyReason()`. Exports are the one exception: they run in `ExportQueue`, in the background, and
  block nothing. An operation that reads or changes a whole folder must first ask
  `exportNotice(for:)`, so it never meets an export into the same folder. Esc in a text field first
  just leaves the field. No per-view Esc handlers (`onExitCommand`, `onKeyPress(.escape)`,
  extra `.cancelAction` buttons).
- Sheets, dialogs and other windows already block commands centrally
  (`modalUIIsPresented()`); views don't re-check this.
- Keep the **Keyboard shortcuts** table in the root `README.md` in sync with any change.

### Workflow step screens

The design mockups (43 screens, light and dark) live outside the repo, in
`~/Developer/personal/projects/mac-mediafold-media/redesign-mockups`. Match them, except the `Drone*` and
`SettingsDrone` ones: that workflow was removed. Settings → General is newer than the mockups and has none.

- **Actions live in the toolbar.** Back (`BackToolbarItem`) is on the left; secondary actions
  (`SecondaryToolbarItem`, `FilterToolbarItem`), then the prominent primary action
  (`PrimaryToolbarItem`) are on the right. Never put step navigation in the content.
- `ExportsToolbarItem()` goes right after `ToolbarSpacer(.flexible)` on every screen, so the ring of
  the background exports is always there.
- The content is a `ScreenColumn(step:)`: a `StepHeader` (title and one-line summary), then
  `RowGroup`s. The column starts again from the top when `step` changes, so pass the step.
- Use `LazyRowGroup` for lists that can be long, and `EmptyScreen` when there is nothing to list yet.
- The sidebar is on every screen: workflows, then the open workflow's steps or the albums. Step
  names and their state come from `WorkflowSteps`; clicking one runs `appState.run(.openStep(…))`.
- `PrimaryToolbarItem` already has `.keyboardShortcut(.defaultAction)` and `.help("… (↩)")`;
  only one per visible step.
- Actions that change files (convert, repair, organize, replace, move) ask first with
  `.confirmation($item)`, where both Return and Esc cancel. The button label ends with
  "…" (e.g. "Organize 12 Files…"). Export iCloud Photos is the exception (owner's choice): Organize
  on an album linked to a folder, and "Organize N Albums", start without a question.
  The *Compare…* sheet of Move to External Drive is itself such a question (Return and Esc close it, and
  in *Compare All…* Return skips to the next file); it asks once more only before trashing an original that
  differs from the file on the drive.
- Step state lives in the service or coordinator (`LocalPhotosService.workflowStep`,
  `ExternalDriveTransferService.step`), not in view `@State`, so commands can drive it.
- Home and Back buttons stay enabled and go through `appState.run(...)`, so a blocked
  click shows the same banner as the shortcut.
- Build screens from `Views/Design`: colors from `Palette`, row icons from `Glyph` (toolbar
  buttons use SF Symbols), `GroupRow`, `RowValue`, `StatusLabel`, `ValueMenu`, `IssueRow`, and the
  button styles `.small` (in rows), `.prominentGlass()` and `.plainGlass()` (toolbar, sheets).
  Sheets use `SheetFrame`.
- Settings panes use the same groups. Settings apply as soon as they change (`Binding.saving`).
- The interface is in English and Polish, from one String Catalog
  (`apps/mac/Mediafold/Localization/Localizable.xcstrings`). SwiftUI literals (`Text`, `Button`,
  `.help`) are keys already. A literal passed to a `String` parameter goes through `L("…")`:
  `L("\(count) files")` for counts, so the plural rules apply (never format the number into a
  string first). Numbers, sizes and dates go through `AppText` and `AppDateText`, which follow
  the interface language. Add the Polish value in the same commit as the English text. Polish
  follows macOS's own wording ("Pokaż w Finderze", "Kosz") and reuses the terms already in the
  catalog (a workflow is a "tryb"; folder names are never translated).
- Sentences have no em dashes, in English or in Polish.
- Run `pnpm strings:check` before committing UI text: it fails when a string is missing from the
  catalog or a key is stale. `pnpm strings:sync` adds new keys; then translate them.

### Verification before committing

- Logic changes are test-first: write a failing XCTest, then implement.
- `pnpm test` (`swift test`) passes; `pnpm build` (xcodebuild) has no compiler warnings. Use `pnpm`
  from the repository root: `npm run …` is rejected by the `devEngines` check in `package.json`.
- SwiftLint (`pnpm lint`) adds no new warnings compared with `main`.
- `pnpm strings:check` passes (the String Catalog matches the code); `pnpm test` checks that every key has Polish.
- Register new Swift files from `Mediafold/` in `Mediafold.xcodeproj/project.pbxproj`, and remove
  deleted ones from it. Tests are only in the Swift package, so they need no entry.
- Offscreen snapshots (`NSHostingView` + `cacheDisplay`) only show layout: Liquid Glass,
  materials, SF Symbols, controls and dark mode don't render. Keep such scratch tests out
  of git (`.git/info/exclude`) and delete them afterwards. Check visuals in the running
  app when they matter.

## Cursor Cloud specific instructions

### Platform constraint (important)

Mediafold is a **native macOS SwiftUI app** (imports `SwiftUI`, `AppKit`,
`Photos`, `Quartz`, `QuickLookUI`; `Package.swift` targets `macOS 26+` and links
macOS-only frameworks). The Cursor Cloud VM is **Linux (Ubuntu x86_64) with no
Xcode/Swift toolchain**, so the following **cannot** run here and require a macOS
host with Xcode 26+:

- Build: `pnpm build` / `pnpm run run` (`xcodebuild`), and `swift build` (`swift` is absent and the module links macOS-only frameworks)
- Strings: `pnpm strings:sync` and `pnpm strings:check`, which build the app first
- Tests: `pnpm test` (`swift test`): the test target links the macOS-only app module
- Running the GUI app itself

Do not attempt these on the cloud VM; they will fail on missing `xcodebuild`/`swift`
or unavailable Apple frameworks. Run build/test/run on macOS + Xcode (see `apps/mac/README.md`).

### What DOES work on the Linux cloud VM

- **Lint:** `pnpm lint` (and `pnpm lint:fix`) work. They shell out to `swiftlint`,
  which has a Linux binary. SwiftLint lints Swift source as text/AST and does not need
  the macOS frameworks, so this is the primary check for app code here.
- **Website:** `pnpm install`, `pnpm landing:dev` and `pnpm landing:build` work. `pnpm landing:test` also needs
  Playwright's Chromium and WebKit: `pnpm --filter @mediafold/landing exec playwright install --with-deps chromium webkit`.

### Gotchas

- Installing the app to `/Applications` is `pnpm run install:app`, not `install`, so `pnpm install`
  does not build or install the app. It calls `xcodebuild` and fails on Linux.
- `swiftlint` is installed to `$HOME/.local/bin/swiftlint` (already on PATH via `~/.profile`)
  by the startup update script, pinned to the project's SwiftLint version (`0.63.3`).

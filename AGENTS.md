# AGENTS.md

Instructions for AI coding agents working in this repository. See `README.md` for the human-facing overview.

## What this is

Schwips is a personal wine-cellar inventory app: a native Mac app in SwiftUI over a SwiftData store, built so an iOS app can follow. The UI is in English and German; all code, identifiers, comments and stored values are English. New bottles arrive through agents (Claude Code, Claude Desktop, Codex), which research them and import them through the app's MCP server.

## Layout

- `app/`: the Swift package (SwiftPM + `make`). Targets: `SchwipsCore` (Foundation, SwiftData, ImageIO: model, operations, import, query logic and the agent tools in `Agent/`; unit-tested), the executable `Schwips` (`App/` and `Views/` shared, `Mac/` Mac-only, `@MainActor` by default), `SchwipsMCP` (product `schwips-mcp`, the MCP server agents start), `SchwipsCoreTests` (Swift Testing, fixtures read through `#filePath`). Platforms are macOS 27 and iOS 27.
- `app/Resources/`: `Info.plist` (URL scheme `schwips`), `Schwips.entitlements`, `Localizable.xcstrings`, `AppIcon.icns` (drawn by `app/Scripts/make-icon.swift`).
- `openspec/`: specs and changes in [OpenSpec](https://openspec.dev) form: `specs/` is current behaviour, `changes/` what is proposed or being built, `config.yaml` the project context. It needs the `openspec` CLI (`npm install -g @fission-ai/openspec`); its skills are installed per machine, not in this repository.

## Build and run

Toolchain: Xcode 27.2, Swift 6.4.2, macOS 27 SDK. In `app/`:

| Command | Result |
|---|---|
| `make app` | `build/Schwips.app` with `schwips-mcp` inside: sandboxed, hardened runtime, signed with "Apple Development" (team `3PT9KVM9AJ`), no provisioning profile (no restricted entitlement yet) |
| `make install` | Copies it to `/Applications/Schwips.app`. Only on the user's request |
| `make release` | `build/release/Schwips-<version>.dmg`, the download (see Releases). Only on the user's request |
| `make test` / `swift test` | The core tests, including the catalog test |
| `make strings` | Syncs the texts the compiler finds into `Resources/Localizable.xcstrings`; new keys need English and German values |
| `make icon` | Redraws `Resources/AppIcon.icns` |

Bundle id `de.juergenalbertsen.schwips`. The store is `~/Library/Containers/de.juergenalbertsen.schwips/Data/Library/Application Support/Schwips/Schwips.store` (photos in its external storage). `$SCHWIPS_HOME` moves the store to a scratch folder; the user tests on the real store, so agents never start the app on it. `$SCHWIPS_MCP_PORT` moves the agent connection off port 47824.

## Releases

Schwips is public and MIT-licensed; people download a DMG from the releases of `albertsen/schwips`. Releasing and publishing happen only on the user's request.

1. Raise `CFBundleShortVersionString` and `CFBundleVersion` in `app/Resources/Info.plist`.
2. `make release` signs with "Developer ID Application" (team `3PT9KVM9AJ`), strips debug symbols, notarizes with the keychain profile `Schwips` (capital S) and staples. It deletes `build/release` first. If the wait for Apple is interrupted, don't rebuild: ask with `xcrun notarytool info <id> --keychain-profile Schwips` (`history` lists the ids) and, once `Accepted`, `xcrun stapler staple` that DMG.
3. The user tests the DMG by hand.
4. `gh release create v<version>` with the DMG. Not as a pre-release: the README links to `releases/latest`.

- Other people's cellars are on released schemas: a released one is never edited, and each change migrates.
- The minimum stays macOS 27, Apple silicon only (decided by the user). The code also compiled for 15 and 26 in December 2026, untested there; with a lower deployment target SwiftPM recorded it as the SDK version too.
- No update check in the app, and prices are in euros only.
- `README.md` is for users and says what the app does and what the AI app does; keep it short and true when features or requirements change. Its pictures are `docs/screenshot.png` and `docs/icon.png` (a rounded 256 px copy of the app icon, which `make icon` does not redraw).

## The MCP server

- **A feature is not done until agents can use it too.** What the user can do with the cellar in the window gets a tool in `Agent/AgentToolCatalog.swift` and `Agent/AgentTools.swift`, with tests.
- An agent starts `schwips-mcp` (in `Schwips.app/Contents/MacOS`, not sandboxed). It speaks MCP on stdio (`MCPSession`) and forwards `tools/list` and `tools/call` as JSON-RPC lines to the app on `127.0.0.1:47824` (`AgentLink`, `Mac/AgentServer.swift`). While the app is closed or the server off, it lists the tools itself and answers calls with the reason.
- `Add to Claude Desktop…` writes `Schwips.mcpb` (`Agent/DesktopExtension.swift`): only a manifest and the icon, with the running copy's `schwips-mcp` as the command. A copy of the helper inside it would lose the app's texts and version.
- The setup guide (`Mac/SetupGuide.swift`, steps in `Mac/SetupGuideSteps.swift`) is the `Window` with id `setup`: opened from Help, Settings and the empty cellar, and by itself once on a fresh install (`SetupGuideLaunch`). Which client name is which agent (`SetupAgent`), the texts per agent (`SetupTexts`) and the CellarTracker addresses are in the core, with tests. It changes nothing in the cellar, so it has no tool. The controls it shares with Settings are in `Mac/AgentSetupControls.swift`.
- `AgentTools` runs on the main context and changes data through `Cellar` without an undo manager, so nothing of an agent's is on Edit → Undo. Tools that await (photo shrinking) ask `mayWrite` again before saving.
- The sandboxed app never opens an agent's path: the helper reads the files of `import_wines` and `add_photos` and sends name and bytes.
- Tool inputs are the stored English identifiers; results, descriptions and errors are in the app's language. Claude Code cuts instructions and descriptions at about 2 KB, so the import rules are the tool `get_import_guide` (`Agent/ImportGuide.swift`) and the pairing rules the `initialize` instructions (`AgentMessages`).

## Imports

- The app is the **only** writer of the store.
- An import is all or nothing: decode and check (`ImportRequest`, messages like "Bottle 2: “vintage” must be a whole number."), shrink the photos off the main actor (`PhotoShrinker`: JPEG, 2400 px, quality 0.85, plus a 240 px thumbnail), insert, one save (`CellarImporter`). Photo files are never moved, changed or deleted.
- A wine's `rating` and `user_notes` are the exception to "a matched wine keeps its data": an import fills them wherever the wine has none, never overwrites, and answers with `kept`. `bottle.personal_rating` is separate and not shown in the window.
- Lists such as a CellarTracker export are imported by the agent, not the app: the rules are the `guide.list` section of `ImportGuide`.
- `ImportRecord` is the ledger: one `imported` record per import. `delete_wine` leaves a `skipped` record with the wine's number, which `nextWineNumber` respects.

## Data model essentials

- `Model/SchemaV2.swift` is current; `SchemaV1` is frozen. The model follows CloudKit's rules from the start: every attribute optional or defaulted, enums as `String` raw values, no `.unique`, optional relationships with inverses, photos `.externalStorage`. A schema change is a new `VersionedSchema` plus a stage in `SchwipsMigrationPlan`, never an edit of a shipped one. `MigrationTests` opens a V1 store.
- `Wine` (the product) is separate from `Bottle` (one per physical bottle, `statusRaw`: `in_stock`, `consumed`, `gifted`). Stock = bottles in stock.
- `Wine.number` is the wine's number: the web app's id for wines copied from it, one above the highest ever given for new ones, unique by the operations. Agents (`wine_number`) and `schwips://wine/<number>` links use it.
- Dedup is signature-based: `Wine.signature` is `Signature.compute` (an exact port of the web app's `computeSignature`, checked against it in `SignatureTests`) over producer, vintage, appellation, vineyard, name, quality level, wine type and the sorted canonical grapes. Editing an identity field recomputes it; any other path that changes those fields must too.
- `qualityLevel` holds only the bare tier (`DOCG`, `VDP.Erste Lage`); `appellation` the named designation (`Brunello di Montalcino`). Keep them non-overlapping.
- Grapes: `Grape` (canonical, German-preferred) + `GrapeAlias` + `WineGrape` (ordered join with `labelName` and `percentage`). No many-to-many relationships.
- `Wine.notes` is the description; `Wine.userNotes` the user's own notes. `dataSourcesJSON` maps field names to `label`, `research` or `user`, plus `importConfidence`. Preserve provenance on any new field; edits in the app mark the field `user`, agents name the source.
- Dates of drunk and purchased bottles are calendar days stored at local noon (`Day`).

## Code rules

- Logic that runs without a display goes into `SchwipsCore` with tests. Views read with `@Query`; views and agent tools change data only through `Cellar` operations.
- Undo: `Cellar.change` runs one user action as one named undo step from value snapshots and writes back only the single values that differ (`CellarSnapshot`, `CellarDiff`), so an agent's later changes survive an undo. SwiftData's own undo is not used: on macOS 27.2 an undone change is never saved. Imports and agent changes are not undoable. A new undoable field must be added to `CellarSnapshot.WineRecord` or `BottleRecord`.
- Lists, filters, search and sort run in memory over fetched wines (`CellarQuery`), with German collation and folding (`TextFolding`).
- Every user-visible text exists in English and German in the one String Catalog; keys are the English text (semantic keys with a default where one English text needs two German ones, e.g. `chip.readyToDrink`). `LocalizationCatalogTests` fails on a missing or untranslated value or a plural without `one` and `other`. Prices, numbers and days go through `CellarFormatting` with an explicit locale.
- Shared views compile for iOS: AppKit only inside `#if os(macOS)` or in `Mac/`; Mac-only styles are mapped in `Views/Common/PlatformStyles.swift`.
- No third-party dependencies without asking.

## Before you're done

Run `swift test` in `app/` after any change to `SchwipsCore`, and `make app` after any app change; fix warnings. After adding texts run `make strings` and add both languages. The user tests every UI change by hand on the real store: build, then say the app is ready for testing.

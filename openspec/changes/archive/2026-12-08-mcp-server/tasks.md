# Tasks

The old import keeps working until group 6 removes it. Every group ends with `swift test` and
`make app` free of warnings. New texts get English and German values (`make strings`).

## 1. Undo that keeps agent changes

- [x] 1.1 Make `CellarDiff` write back single wine and bottle values (provenance per key, match key
      recomputed); verify with `UndoTests` that a change made without an undo manager survives
      undo and redo of an earlier step on the same wine and on the same bottle

## 2. Protocol, helper and switching on

- [x] 2.1 Add `SchwipsCore/Agent/` protocol code (`JSONRPC`, `MCPSession`, `AgentLink` on port
      47824 with `SCHWIPS_MCP_PORT`, `AgentMessages`, an empty `AgentToolCatalog`), adapted from
      Buchhalter; verify with tests using a fake backend: initialize, ping, unknown method,
      closed, off, lost connection, offline list followed by `list_changed`
- [x] 2.2 Add the `SchwipsMCP` target and product `schwips-mcp`, copy and sign it in `make app`,
      include it in `make strings`; verify `codesign -v build/Schwips.app` and that piping an
      `initialize` line into the bundled helper prints a response
- [x] 2.3 Add `AgentServer`, `AgentConnection` and the `network.server` entitlement (loopback only,
      `hello` first, 256 MB line cap, disconnect all when switched off); verify the line cap and
      the `hello` rule with core tests of the buffer and handshake
- [x] 2.4 Add the Settings `MCP Server` tab (checkbox, status box, connect lines, help sheet) next
      to the current one, and the sidebar line; verify the connect lines with a test of paths
      with spaces and `LocalizationCatalogTests`
- [x] 2.5 Hand test (user): the tab and sidebar in English and German, on and off, kept after
      relaunch; the copied Claude Code line connects and the count shows 1; closed and off each
      give their message

## 3. Reading the cellar

- [x] 3.1 Add `list_wines`, `get_wine` and `list_grapes`; verify with `AgentTools` tests that
      lists, search, filters and sort give `CellarQuery`'s results, enums come localized, links
      are present and an unknown number gives its message
- [x] 3.2 Add `get_photo` returning image content at most 1600 px; verify with a test that checks
      size and type
- [x] 3.3 Write the `initialize` instructions with the pairing rules, in both languages; verify
      with a test that they and every tool description stay under 2,048 characters
- [x] 3.4 Hand test (user): ask Claude Code which wine goes with a dish and open a link; ask it to
      show a label photo

## 4. Changing the cellar

- [x] 4.1 Add `Cellar.update` (many values, grapes, residual sugar, acidity, organic, vegan,
      links, source; all or nothing) and `update_wine`; verify with tests for validation messages,
      nothing saved on failure, provenance, learned synonyms and a recomputed match key
- [x] 4.2 Add `add_bottle`, `remove_bottle`, `mark_drunk`, `set_drunk_date` and
      `set_bottle_location` on the existing operations; verify with tool tests, including a
      future day and removing a drunk bottle
- [x] 4.3 Add `delete_wine` with the ledger entry and the new `nextWineNumber`; verify with tests
      that bottles, grape links and photos go and the number is not reused
- [x] 4.4 Add `add_photos` and `remove_photo`, with the helper inlining file paths; verify with
      tests for the main photo, a relative path, a missing file and a non-image, and that the
      source files are unchanged
- [x] 4.5 Record each change for `Last change`, with localized names; verify with a test that
      reads record nothing and no tool registers an undo step; check the tool kinds in the catalog
- [x] 4.6 Hand test (user): let an agent edit, rate, mark drunk, add a photo and delete a test
      wine while its detail and photo viewer are open; check `Last change` and that ⌘Z only undoes
      your own steps

## 5. Importing

- [x] 5.1 Turn `ReviewFile` into `ImportRequest` (optional `wine_number`, no `confidence` or
      `generated_at`), record `agent-<uuid>` in the ledger and write nothing on failure; verify
      with the adapted importer, validation and fixture tests
- [x] 5.2 Add `import_wines` (photos inlined by the helper, server still on before saving); verify
      with tool tests for new wine, second bottle, named number, one bad bottle and switched off
      during shrinking
- [x] 5.3 Show the importing and success banner and NEW marks for agent imports, no failure
      banner; verify the banner texts with `LocalizationCatalogTests`
- [x] 5.4 Add `get_import_guide` in both languages from the rules in
      `.claude/commands/import-wines.md`; verify by comparing it rule by rule with that file and
      that every allowed value it names matches the enums
- [x] 5.5 Hand test (user): give Claude Code and Claude Desktop paths to label photos, ask for an
      import, and check wine, bottle, photos, banner, NEW and that the files are untouched

## 6. Removing the old paths

- [x] 6.1 Remove `ReviewInbox`, `RuntimeFolder`, `WebCopyModel`, `WelcomeSheet`, the
      `SchwipsWebCellar` target, the web-copy operations, `recordSkipped`, the failed and copied
      banners, their tests, fixtures, texts and the two file entitlements; move `seedGrapes` to
      run at launch and `Error.message` to its own file; verify `swift test`, `make app` and that
      `grep -rniE 'webcellar|runtimefolder|incoming/' app/Sources` finds nothing
- [x] 6.2 Update the sidebar line, Settings (only the `MCP Server` tab) and the empty cellar view;
      verify with a test that an empty cellar is seeded once
- [x] 6.3 Delete `.claude/commands/import-wines.md` and `recommend.md`; update `AGENTS.md` (layout,
      MCP server, imports, no `sqlite3` reading, the rule that a feature adds its agent tool) and
      `README.md` (setup, daily use); verify neither file mentions the removed commands or folder
- [x] 6.4 Hand test (user): your cellar is complete after the update, no welcome sheet appears,
      Settings and the sidebar look right in both languages

## 7. End to end

- [x] 7.1 Run the unbundled app and helper with a scratch `SCHWIPS_HOME`, another
      `SCHWIPS_MCP_PORT` and `-agentServerEnabled YES`, and drive import, list, update and delete
      over stdio; verify each answer, and that the real store was never opened

## 8. Claude Desktop extension

- [x] 8.1 Replace the Claude Desktop line with the `Add to Claude Desktop…` button that writes
      `Schwips.mcpb` and opens it with Claude Desktop; verify with tests that the zip unpacks and
      the manifest names the running copy's helper, `LocalizationCatalogTests` and `make app`;
      update `README.md`
- [x] 8.2 Hand test (user): click the button, install in Claude Desktop, ask about your wines, in
      the app's language

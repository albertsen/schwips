# Tasks

Every group ends with `swift test` and `make app` in `app/` free of warnings. New texts get
English and German values (`make strings`).

## 1. The guide window and how it opens

- [x] 1.1 Add the core decision for opening at launch; verify with tests for a fresh install, a
      filled cellar, a stored server setting (on and off) and an already shown guide
- [x] 1.2 Add the `setup` window with its five empty steps, `Back`, `Continue` and `Done`, the Help
      menu item, the Settings link, the empty cellar button (`AgentsLine.openSetup`) and the
      opening at launch; verify with `make app` and `LocalizationCatalogTests`, and that no use of
      `Open Settings…` is left in the catalog
- [x] 1.3 Hand test (user): the three entry points; a second opening keeps the step; the window is
      not restored after a relaunch; with a scratch cellar and both defaults keys removed it opens
      by itself exactly once

## 2. Turning on, picking and connecting

- [x] 2.1 Record the client names Claude Code, Claude Desktop and Codex send in `initialize`; add
      `SetupAgent` with its matching and publish the connected names from `AgentServer`; verify
      with tests that use the recorded names, an unknown one and `another`
      (Codex’s names are from its source and binary, 0.174.0, not from a live session; 2.3 confirms
      them. Claude Desktop’s `claude-ai` from the logs was outdated; the hand test showed it, and the
      current `local-agent-mode-Schwips` is from its code)
- [x] 2.2 Build the server, agent and connect steps, moving the copy box and the Claude Desktop
      button where both Settings and the guide use them; verify with tests that each agent's
      instructions and command exist in both languages
- [x] 2.3 Hand test (user): in English and German, connect Claude Code, Claude Desktop and Codex
      from the guide and see each confirmed; the server-off notice; Settings looks as before

## 3. Examples

- [x] 3.1 Add the example sentences per agent in core and build the examples step; verify with
      tests for the Claude Desktop variant and both languages
- [x] 3.2 Hand test (user): copy each sentence into an agent and check it does what its line says,
      including the Finder path tip with Claude Desktop

## 4. CellarTracker

- [x] 4.1 Add `rating` and `user_notes` to the import's wine (catalog schema, checks, importer,
      `kept` in the result); verify with importer and tool tests: new wine, fill only what is
      empty, repeated import, `wine_number`, rating 6 imports nothing, notes sourced `user`
- [x] 4.2 Add the list section to the import guide and update the two tool descriptions; verify with
      tests that both languages carry the score table and the two questions, and that every
      description stays under 2,048 characters
- [x] 4.3 Build the CellarTracker step with its three links; verify the addresses with a test, then
      (user) download the three files from a real account and correct the step's ⌘S note and the
      guide's rules where the files differ from the design
      (Done per the user, who reported no differences; the files were not compared by the agent)
- [x] 4.4 Hand test (user): give an agent the export with a scratch cellar; it asks about overlaps
      and research, and stars, notes, drunk bottles and counts match CellarTracker

## 5. Integration

- [x] 5.1 Update `README.md` (guide, CellarTracker) and `AGENTS.md` (the `setup` window, the list
      rules) and verify the README's menu and button names against the catalog

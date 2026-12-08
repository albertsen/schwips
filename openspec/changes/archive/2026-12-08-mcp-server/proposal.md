# Proposal

## Why

Only Claude Code, inside this repository, can work with the cellar, and only through detours: it
writes review files for the app to pick up and reads the app's database with `sqlite3`. An MCP
server lets any local agent (Claude Code, Claude Desktop, Codex) answer questions about the
cellar, import new wines and edit it directly, with the app's own rules.

## What Changes

- Schwips gets an MCP server for agents on the same Mac, usable while the app is open. It is off
  until switched on in Settings.
- Agents can do everything with the cellar that the window can do.
- Agents can also do what the window cannot: delete a wine, change grapes and other imported
  facts, and add or remove photos.
- Agents import wines they have researched, with label photos given as files on the Mac. The
  files are left untouched. The app shows the import banner and marks new wines NEW, as today.
- Agents can answer questions such as "which wine goes best with my food?" from the stock.
- The import rules and pairing rules move from the Claude Code commands into the server, so every
  agent gets them.
- Agent changes are not on Edit → Undo, and never get undone by the user's own ⌘Z.
- Settings shows the MCP server with its status, the lines that connect Claude Code and Codex
  and a button that adds Schwips to Claude Desktop; the sidebar shows when the server is on.
- Everything an agent receives is in the app's language (English or German).
- **BREAKING** The review-file import is removed: no folder watching, no `incoming/review/`, no
  review JSON or Markdown, no failed-import banner.
- **BREAKING** `/import-wines` and `/recommend` are deleted.
- **BREAKING** The copy of the old web app's cellar is removed, with the Welcome sheet and the
  runtime folder setting. Files already in `runtime/` stay on disk.
- A new rule in `AGENTS.md`: a feature is not done until agents can use it too.

Not part of this change: a server on iPhone or iPad, access from other computers, keys or
passwords, agents changing Settings or the window's list, filters, sort or selection, videos,
and refusing a photo that was imported before.

## Capabilities

### New Capabilities

- `agent-server`: switching the MCP server on, connecting agents, its status in the app, the
  language and errors agents get, and how agent changes relate to undo.
- `agent-cellar-access`: what agents can read and change in the cellar.
- `wine-import`: how new bottles and their photos get into the cellar.

### Modified Capabilities

None. `openspec/specs/` is empty, so the removed behaviour has no spec to delete from.

## Impact

- New: agent code in `SchwipsCore`, a helper executable `schwips-mcp` inside `Schwips.app`, the
  app-side listener, the `network.server` entitlement.
- Removed: `SchwipsWebCellar`, `ReviewInbox`, `RuntimeFolder`, `WebCopyModel`, `WelcomeSheet`,
  the web-copy operations, tests and fixtures, the user-selected-files and bookmark entitlements,
  both files in `.claude/commands/`.
- Changed: Settings, sidebar, import banner, empty cellar view, the importer's input, undo
  (writes back single fields), the String Catalog, `README.md`, `AGENTS.md`.
- The data model does not change. No third-party dependencies.
- Setup on this Mac: each agent is given the server once.

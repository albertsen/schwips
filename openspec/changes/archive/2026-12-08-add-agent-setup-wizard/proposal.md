# Proposal

## Why

Bottles only get into Schwips through an agent, but setting one up means finding Settings → MCP
Server and knowing what to do there, and nothing in the app says what to ask the agent
afterwards. A guided setup takes a new user from an empty cellar to a connected agent with
example requests, including bringing over a cellar from CellarTracker.

## What Changes

- New setup guide in its own window, step by step: turn on the MCP server, pick an agent
  (Claude Code, Claude Desktop, Codex or another), connect it, see what to ask it, and
  optionally move over from CellarTracker.
- The guide switches the server on itself, offers the command or the Claude Desktop button, and
  confirms live that the chosen agent has connected. No step blocks the next.
- The examples are sentences to copy: importing label photos, food pairing, keeping the cellar
  current and asking about it.
- The CellarTracker step has links that download stock, consumed bottles and tasting notes from
  the user's account, and the sentence to give the agent.
- The guide opens by itself once, only on a fresh install (empty cellar, server never switched
  on). It is always available from Help → `Set Up Your Agent…` / `Agent einrichten…`, from
  Settings → MCP Server and from the empty cellar.
- The empty cellar's `Open Settings…` button becomes `Set Up Your Agent…`.
- `import_wines` takes a wine's star rating and the user's notes.
- The import guide gets rules for list exports such as CellarTracker's: ask before adding wines
  already in the cellar, ask whether to research, convert 100-point scores to stars, keep all
  tasting notes.

Not part of this change: a CellarTracker import inside the app, Schwips signing in to
CellarTracker, wishlists and pending purchases, and a guide on iPhone or iPad.

## Capabilities

### New Capabilities

- `agent-setup-guide`: when and from where the setup guide opens, its steps, how it confirms the
  connection, the example requests and the CellarTracker instructions.

### Modified Capabilities

- `wine-import`: the empty cellar and first launch change; imports carry rating and notes; the
  import rules cover list exports.
- `agent-server`: the commands in Settings are copied with a copy icon instead of a button, like
  everything the guide offers to copy.

## Impact

- New: the guide window (`Schwips/Mac/`), its testable logic and texts (`SchwipsCore/Agent/`).
- Changed: Help menu, Settings → MCP Server, empty cellar view, `AgentServer` (which agents are
  connected), `import_wines` (schema, checks, importer, result), the import guide, the String
  Catalog, `README.md`, `AGENTS.md`.
- The data model does not change: rating and notes already exist on a wine. No third-party
  dependencies.
- The CellarTracker links rely on its
  [export addresses](https://support.cellartracker.com/article/29-exporting-data), used by the
  user's own signed-in browser. Schwips never sees the account.

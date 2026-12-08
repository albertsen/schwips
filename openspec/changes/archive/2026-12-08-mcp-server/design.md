# Design

## Context

See `proposal.md` for the motivation. What shapes the approach:

- The app is sandboxed, is the only writer of the store, and changes data through `Cellar`
  operations in `SchwipsCore`.
- Buchhalter (`~/dev/buchhalter`) already has an MCP server of this shape: `Agent/` in its core,
  a `buchhalter-mcp` helper in the bundle, `AgentServer` and `AgentConnection` in the app. It is
  the template. Its JSON-RPC, session and link code is copied and adapted, not shared as a package.
- The importer already takes a decoded value plus prepared photos and saves all or nothing.
- Undo is snapshot-based, and `CellarDiff` writes back whole wine and bottle records.

## Goals / Non-Goals

**Goals:**

- All tool logic in `SchwipsCore`, tested without a display or a socket.
- No change to the data model.

**Non-Goals:**

- MCP resources or prompts, HTTP transport, authentication.
- A package shared with Buchhalter.

## Decisions

### A stdio helper in front of the running app

`schwips-mcp` (new target `SchwipsMCP`, in `Schwips.app/Contents/MacOS`, signed without
entitlements) speaks MCP on stdin and stdout. It forwards `tools/list` and `tools/call` as
JSON-RPC lines over TCP to the app on `127.0.0.1:47824` (`SCHWIPS_MCP_PORT` overrides; 47823 is
Buchhalter's). The first line must be a `hello`; anything else closes the connection. The app
listens whenever it runs, so it can answer "off" instead of nothing. While the app is closed or
off, the helper lists the tools from its own copy of the catalog and sends `list_changed` once the
app is reachable. The app needs `com.apple.security.network.server`.

Chosen by the user over an HTTP server in the app (no stdio for Claude Desktop, and web pages must
be guarded against) and a helper that opens the store (a second writer).

### Layout

| Place | Content |
|---|---|
| `SchwipsCore/Agent/` | `JSONRPC`, `MCPSession`, `AgentLink`, `AgentMessages`, `AgentToolCatalog`, `AgentTools`, `AgentEncoding`, `ImportGuide` |
| `SchwipsMCP/` | `main.swift`, `AppLink` |
| `Schwips/Mac/` | `AgentServer`, `AgentConnection`, the Settings tab |

The existing `JSONValue` is reused. `AgentTools` runs on the main actor with the container's main
context, so `@Query` views update by themselves, and uses `Cellar` without an undo manager.

### Tools

| Tool | Kind |
|---|---|
| `list_wines`, `get_wine`, `get_photo`, `list_grapes`, `get_import_guide` | read |
| `import_wines`, `update_wine`, `add_bottle`, `mark_drunk`, `set_drunk_date`, `set_bottle_location`, `add_photos` | change |
| `delete_wine`, `remove_bottle`, `remove_photo` | destructive |

`list_wines` runs `CellarQuery`, so matches and order cannot differ from the window. One
`update_wine` covers every wine value, so a correction is one all-or-nothing call: a new
`Cellar.update` validates everything with `WineField`'s rules, then saves once. A `source`
argument (`label`, `research`, `user`) is required when facts change; rating and notes need none.

Inputs use the stored English identifiers; the schema descriptions pair each with its localized
name. Results carry the localized names.

### Claude Desktop gets a desktop extension

Chosen by the user over a JSON entry to paste, which was unclear. The app writes `Schwips.mcpb`
into its temporary folder and opens it with Claude Desktop. The bundle holds only `manifest.json`
and the icon; its command is the absolute path of the running copy's `schwips-mcp`. A copy of the
helper inside the bundle was rejected: the helper takes its texts and version from the app around
it, so a copy would be English only and go stale with updates. The zip is written by a few lines
in the core (no compression, no dependency).

The format's documentation does not mention commands outside the bundle. Claude Desktop
18.35363.2 only substitutes variables in the command and never reads `entry_point`.

### Guidance: short instructions plus a guide tool

Claude Code truncates server instructions and tool descriptions at about 2 KB, too little for the
import rules. The `initialize` instructions hold the pairing rules and "call `get_import_guide`
before importing"; the guide tool returns the rules now in `.claude/commands/import-wines.md`,
without its file and database steps. As today, an import needs no separate approval. Rejected:
MCP prompts, which agents do not call on their own.

### The helper reads photo files, the app shrinks them

The sandboxed app never opens an agent's path. For `import_wines` and `add_photos` the helper
accepts absolute and `~` paths, reads each file and replaces the path with its name and base64
bytes. The app shrinks off the main actor with `PhotoShrinker`, then writes. Shrinking in the
helper was rejected: the app would store data it had not produced.

`get_photo` returns MCP image content downscaled to 1600 px, which keeps the result under Claude
Desktop's 1 MB limit.

### The import input

`ReviewFile` becomes `ImportRequest`, same field names, with these differences: `dedup` becomes an
optional `wine_number` (then `wine` may be omitted); `confidence` and `generated_at` go. Each
successful call writes one `ImportRecord` (`fileName` = `agent-<uuid>`), which keeps the
last-import line and banner working. Failures write nothing. The app checks again that the server
is still on after shrinking and before saving.

### Numbers of deleted wines

`delete_wine` writes an `ImportRecord` with status `skipped` holding the number, and
`nextWineNumber` is one above the highest number in the wines or the ledger. This avoids a schema
version for one integer.

### Undo writes back single values

`CellarDiff` today restores whole records, so undoing the user's edit would also revert what an
agent changed on the same wine or bottle since. The diff changes to per-field values (per key for
the provenance map), and the match key is recomputed after applying instead of restored. Rejected:
clearing the undo stack on an agent change, which the spec forbids.

### Removal and what moves

`seedGrapes` and `GrapeSeed` move out of `WebCellar.swift` and run at launch when the cellar has
no wines and no grapes. `Error.message` moves out of `WebCopyModel.swift`. The user-selected-files
and bookmark entitlements go with the folder.

## Risks / Trade-offs

- [Any process of this user can use the cellar while the server is on] → off by default, loopback
  only, shown in the sidebar.
- [A retried import adds the bottles twice] → accepted by the user; the "app quit" message tells
  the agent to check first, and a bottle can be removed.
- [Many large photos make one very long line] → the line buffer appends without rescanning and
  caps a call at 256 MB with a clear error.
- [A field being edited in the window saves over an agent's change] → accepted; it is the user's
  later action.
- [Deleting a wine that a view still holds] → views select by number from `@Query`; hand-tested
  with the detail and photo viewer open.
- [Two copies of Schwips running] → the second shows "Can’t start the MCP server".
- [Moving the app breaks an agent's configured path] → Settings shows the running copy's lines;
  the Claude Desktop button is clicked again.
- [A later Claude Desktop refuses a command outside the extension] → the command under
  `How to connect other agents…` still works in its configuration file.

## Migration Plan

1. The store needs no migration; old `ImportRecord` rows keep counting for the last import.
2. After `make install` the user switches the server on and adds it to each agent.
3. `runtime/` is no longer read. The user may delete it; nothing does so automatically. It stays
   in `.gitignore`.

Rollback: install the previous build. It reads the same store and asks for the folder again only
if its preference is gone.

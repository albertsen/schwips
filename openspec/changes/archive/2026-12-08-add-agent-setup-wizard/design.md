# Design

## Context

See `proposal.md` for the motivation. What shapes the approach:

- Settings → MCP Server (`Mac/AgentsSettingsPane.swift`) already has the checkbox, the setup lines
  (`AgentSetupLines`), the Claude Desktop button and the copy box. The last two are private there.
- `AgentServer` counts connections but keeps no names, although each helper's `hello` carries the
  agent's name and version.
- The helper connects only when the agent lists or calls tools. With the server off it does not
  stay connected, so an agent that started earlier appears at its next call.
- `import_wines` takes a rating per bottle (`personal_rating`), which the window does not show.
  The window's stars and notes are `Wine.rating` and `Wine.userNotes`.
- The importer ignores the wine data of a bottle that matches an existing wine.

## Goals / Non-Goals

**Goals:**

- Everything that can be tested without a display in `SchwipsCore`: when to open, which client
  name is which agent, the sentences per agent, the export addresses.
- No change to the data model.

**Non-Goals:**

- Reading CellarTracker files in the app, or any network request by the app.
- Detecting which agents are installed (beyond Claude Desktop, as today).
- A tool for the guide: it sets up the connection an agent needs, and changes nothing in the
  cellar.

## Decisions

### A second `Window` scene

`Mac/SetupGuide.swift` holds a `Window` with id `setup`, not restored after a relaunch, not opened
by the system at launch and not listed in the Window menu. `Window` gives one instance, so opening
it again only brings it forward and keeps its step. Closing it discards the step. A sheet on the
main window was rejected by the user: the window has to stay open next to Terminal or Claude.

The copy box and the Claude Desktop button move out of the Settings file so both use them. The
step is plain view state; no navigation stack.

### Entry points

`CommandGroup(replacing: .help)` holds the menu item, replacing the empty system help entry. The
empty cellar is shared code, so `AgentsLine` gets an `openSetup` closure next to `openSettings`,
which only the Mac fills in.

### Opening on a fresh install

A core function decides from three facts: no wines, no stored value for `agentServerEnabled`, no
stored `agentSetupShown`. The main window asks it once and sets `agentSetupShown` when it opens
the guide. The checkbox's key is only written when the user changes it, so its absence means
"never switched". A stored "has launched" flag was rejected: it would be missing on this Mac's
existing install too.

### Knowing which agent is connected

`AgentConnection` keeps the `hello`'s client info, and `AgentServer` publishes the names of the
connected agents next to `connectedCount`. A core `SetupAgent` enum matches a name to Claude
Code, Claude Desktop or Codex, ignoring case; `another` matches any. The names the three really
send are recorded before the matcher is written (task 2.1), not assumed. Claude Desktop names its
client of a local server after the server (`local-agent-mode-Schwips`), so that prefix counts; the
`claude-ai` of its older versions still does. Once the step has shown
"connected", it stays so while the step is open, even if the agent disconnects.

Counting any connection as success was rejected: with Claude Code already connected, setting up
Claude Desktop would report success at once.

### Texts

Instructions and sentences are catalog entries read through `SchwipsCore`, like `AgentMessages`,
so tests can check both languages per agent. Quoted button names inside instructions must match
the button's own text.

### CellarTracker links

The three buttons open `https://www.cellartracker.com/xlquery.asp?Format=csv&Table=<table>` with
`Inventory`, `Consumed` and `Notes`, without user or password: CellarTracker documents that a
signed-in browser may omit them. The website's Export button was rejected as the instruction: its
article names no way to export consumed bottles and notes from there, and the menus would have to
be described in prose.

### Rating and notes in `import_wines`

`rating` and `user_notes` join the import's `wine` object, so they are checked like the rest. The
importer applies each only where the wine has none, whether the bottle creates the wine, matches
it or names it with `wine_number`, and records the notes' source as `user`. The result gets a
`kept` list of wines whose existing rating or notes differed from the imported ones.
`personal_rating` stays as it is.

Overwriting was rejected: an import cannot be undone. Merging notes was rejected: a repeated
import would double them.

### The import guide

A new section `guide.list` in `ImportGuide`, in both languages, states the rules of the spec and
that they replace the label rules about prices, sources and research where they differ. It
describes values by meaning, not by CellarTracker's column names, which its documentation does
not list. It adds: calls of about 20 wines; try Windows-1252 if umlauts are broken; `rating` and
`user_notes` go in `wine`; on a `kept` wine, ask before changing it with `update_wine`. The
descriptions of `get_import_guide` and `import_wines` name lists besides label photos.

## Risks / Trade-offs

- An agent renames its MCP client → the step keeps waiting although the connection works.
  Continue is never blocked, and Settings still shows the count.
- CellarTracker changes or removes the export addresses → the buttons stop working; the rest of
  the guide is unaffected.
- The exported files are not verified yet (columns, encoding, whether the browser saves or shows
  them) → task 4.3 tries them with a real account before the change is done.
- The import rules are followed by the agent, not enforced by the app → the app only guarantees
  all-or-nothing calls and that ratings and notes are never overwritten.
- A large cellar means many calls and, with research, a long session → the agent asks first.

# agent-server Specification

## Purpose

Lets agents on the same Mac work with the cellar through an MCP server while Schwips is open,
under the user's control and without disturbing the user's own work in the window.

## Requirements

### Requirement: The server is switched on in Settings
Settings SHALL have an `MCP Server` / `MCP-Server` tab with the checkbox `MCP Server enabled` /
`MCP-Server aktiviert`, off at first. The choice SHALL be kept on this Mac across launches.

#### Scenario: First launch
- **WHEN** the user opens the tab on a Mac where the server was never switched on
- **THEN** the checkbox is off and agents cannot use the cellar

#### Scenario: What the tab explains
- **WHEN** the user opens the tab
- **THEN** under the checkbox it reads "While Schwips is open, an agent such as Claude or Codex can
  do what you can do in the app, and more: recommend wines, import new bottles with their label
  photos, and edit or delete wines." / "Solange Schwips geöffnet ist, kann ein Agent wie Claude
  oder Codex alles tun, was du in der App tun kannst, und mehr: Weine empfehlen, neue Flaschen mit
  ihren Etikettfotos importieren und Weine bearbeiten oder löschen."

#### Scenario: Switched off while connected
- **WHEN** the user clears the checkbox while an agent is connected
- **THEN** every agent is disconnected at once and no further change of theirs is saved

### Requirement: Only agents on this Mac can connect
The server SHALL accept connections from this Mac only, without a key or password. It SHALL NOT
be reachable from the network, and SHALL refuse a connection that does not start as Schwips's own
helper does, such as a request a web page sends.

#### Scenario: Request from a web page
- **WHEN** a web page sends an HTTP request to the server's port
- **THEN** the connection is closed and nothing of the cellar is sent

### Requirement: Settings shows the server's status
The tab SHALL show a status box that updates while open: the state (off, on, or unable to start),
the number of connected agents, the last change by an agent since the app was opened, and the last
import.

#### Scenario: The labels
- **WHEN** the user opens the tab
- **THEN** the state is `Off` / `Aus` (grey), `On` / `An` (green) or `Can’t start the MCP server` /
  `MCP-Server kann nicht starten` (red), followed by `Connected` / `Verbunden`, `Last change` /
  `Letzte Änderung` and `Last import` / `Letzter Import`
- **AND** a missing change reads `None yet` / `Noch keine`, a missing import `None yet` /
  `Noch keiner`

#### Scenario: The server cannot start
- **WHEN** the connection for agents cannot be opened
- **THEN** the tab reads "The connection for agents couldn’t be opened. Agents can’t use the cellar
  until it starts." / "Die Verbindung für Agenten konnte nicht geöffnet werden. Agenten können den
  Keller erst verwenden, wenn sie startet." with a `Try Again` / `Erneut versuchen` button

#### Scenario: After an agent's change
- **WHEN** an agent adds a bottle while the tab is open
- **THEN** `Last change` shows the day, the time and the change as the app names it, with the wine

#### Scenario: Reading is no change
- **WHEN** an agent only lists or reads wines
- **THEN** `Last change` stays as it was

#### Scenario: On with no agent yet
- **WHEN** the server is on and no agent has connected
- **THEN** the tab also shows "Add Schwips to your agent below, then ask it about your wines." /
  "Füge Schwips unten zu deinem Agenten hinzu und frag ihn dann nach deinen Weinen."

### Requirement: Settings offers the lines that connect an agent
The tab SHALL have a section `Connect an agent` / `Einen Agenten verbinden` with one row each for
Claude Code, Claude Desktop and Codex. The Claude Code and Codex rows SHALL hold the command for
the running copy of Schwips with a copy icon, labelled `Copy` / `Kopieren`.

#### Scenario: The section's texts
- **WHEN** the user looks at the section
- **THEN** it reads "Add Schwips to your agent once. It connects by itself whenever Schwips is
  open." / "Füge Schwips einmal zu deinem Agenten hinzu. Er verbindet sich von selbst, wenn
  Schwips geöffnet ist."

#### Scenario: Another agent
- **WHEN** the user clicks `How to connect other agents…` / `Andere Agenten verbinden…`
- **THEN** a sheet shows the command any MCP client needs and a `Done` / `Fertig` button

#### Scenario: Pasting the Claude Code line
- **WHEN** the user pastes the copied Claude Code command into the Terminal, with the server on
- **THEN** Claude Code can list the wines in stock, in any folder

### Requirement: Settings adds Schwips to Claude Desktop
The Claude Desktop row SHALL hold an `Add to Claude Desktop…` / `Zu Claude Desktop hinzufügen…`
button that creates a desktop extension (`Schwips.mcpb`, with the app's icon) for the running
copy's server and opens it with Claude Desktop.

#### Scenario: Adding to Claude Desktop
- **WHEN** the user clicks the button and installs the extension, with the server on
- **THEN** Claude Desktop can list the wines in stock, without the user editing a file

#### Scenario: Before clicking
- **WHEN** Claude Desktop is installed
- **THEN** the note under the button reads "Claude Desktop then asks you to install it." /
  "Claude Desktop fragt dann, ob es installiert werden soll."

#### Scenario: Without Claude Desktop
- **WHEN** Claude Desktop isn't installed
- **THEN** the button is disabled and the note reads "Claude Desktop isn’t installed." / "Claude
  Desktop ist nicht installiert."

#### Scenario: The extension can't be opened
- **WHEN** the extension can't be written or Claude Desktop can't be opened with it
- **THEN** the note reads "Claude Desktop couldn’t be opened." / "Claude Desktop konnte nicht
  geöffnet werden."

### Requirement: The sidebar shows that the server is on
While the server is on, the bottom of the sidebar SHALL show `MCP Server enabled (n)` /
`MCP-Server aktiviert (n)` with the number of connected agents, below the last-import line. A click
SHALL open Settings. While the server is off, the line SHALL NOT show.

#### Scenario: One agent connects
- **WHEN** the server is on and Claude Code connects
- **THEN** the line reads `MCP Server enabled (1)`

### Requirement: Agents learn why the cellar cannot be reached
An agent SHALL always see the tools. A call that cannot reach the cellar SHALL fail with the
reason. With the app closed: "Schwips isn’t open. Open Schwips and try again." / "Schwips ist
nicht geöffnet. Öffne Schwips und versuche es noch einmal." With the server off: "Schwips’s MCP
server is off. Turn on “MCP Server enabled” in Schwips’s Settings → MCP Server." / "Der MCP-Server
von Schwips ist aus. Schalte „MCP-Server aktiviert“ in den Einstellungen von Schwips unter
MCP-Server ein."

#### Scenario: App opened after the agent
- **WHEN** an agent's call fails because Schwips is closed, the user opens it, and the agent calls
  again
- **THEN** the second call succeeds without restarting the agent

#### Scenario: App quits during a change
- **WHEN** Schwips quits before a change's answer reaches the agent
- **THEN** the agent is told the app isn't open and to check what was saved before trying again

### Requirement: Agents receive the app's language
Tool descriptions, guidance, results and error messages SHALL be in the app's language, including
the names of colours, types and statuses. Wine data SHALL NOT be translated.

#### Scenario: German app
- **WHEN** the app runs in German and an agent reads a red wine
- **THEN** the colour is given as `Rot`, and the description stays as stored

### Requirement: Agent changes stay outside the user's undo
An agent's change SHALL NOT appear in Edit → Undo and SHALL NOT clear the user's undo steps.
Undoing or redoing a user's step SHALL change only the values that step changed.

#### Scenario: Undo after an agent edited the same wine
- **WHEN** the user changes a wine's region, an agent then rates the same wine, and the user
  presses ⌘Z
- **THEN** the region is restored and the agent's rating stays

#### Scenario: Nothing of the user's to undo
- **WHEN** only an agent has changed the cellar since the app was opened
- **THEN** Edit → Undo is unavailable

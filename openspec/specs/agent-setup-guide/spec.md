# agent-setup-guide Specification

## Purpose
Guides the user through connecting an agent to Schwips and shows what to ask it, on a fresh
install by itself and at any later time on request.

## Requirements

### Requirement: The guide opens by itself on a fresh install
The setup guide SHALL open by itself when Schwips starts with an empty cellar, on a Mac where the
MCP server was never switched on or off and the guide has not opened before. It SHALL open at
most once this way.

#### Scenario: Fresh install
- **WHEN** Schwips is opened for the first time
- **THEN** the guide's window opens in front of the main window, at its first step

#### Scenario: Closed without finishing
- **WHEN** the user closes the guide at once and opens Schwips again
- **THEN** only the main window opens

#### Scenario: Existing cellar
- **WHEN** a user with wines in the cellar opens the version that has the guide
- **THEN** the guide does not open by itself

### Requirement: The guide can be opened at any time
The Help menu SHALL have `Set Up Your Agent…` / `Agent einrichten…`. Settings → MCP Server SHALL
have a link `Guide me through the setup…` / `Schritt für Schritt einrichten…` in its
`Connect an agent` section, and the empty cellar a `Set Up Your Agent…` / `Agent einrichten…`
button. Each SHALL open the guide's window at its first step, or bring an open one to the front.

#### Scenario: From the menu with a filled cellar
- **WHEN** the user chooses Help → `Set Up Your Agent…`
- **THEN** the guide opens at its first step

#### Scenario: Already open
- **WHEN** the guide is open at its third step and the user chooses the menu item again
- **THEN** the same window comes to the front, still at the third step

### Requirement: The guide is a window with steps
The guide SHALL be its own window titled `Set Up Your Agent` / `Agent einrichten` with five steps
in this order: server, agent, connect, examples, CellarTracker. `Back` / `Zurück` and `Continue` /
`Weiter` SHALL move between them, and the last step SHALL offer `Done` / `Fertig`, which closes
the window. The main window SHALL stay usable.

#### Scenario: Never blocked
- **WHEN** the server is off or no agent is connected
- **THEN** `Continue` is still available on every step but the last

#### Scenario: Another agent afterwards
- **WHEN** the user goes back from the examples to the agent step and picks Codex
- **THEN** the connect step and the sentences show Codex's version

### Requirement: The first step turns the server on
The first step SHALL be headed `Turn on the MCP server` / `MCP-Server einschalten`, explain what
the server is for, and hold the same `MCP Server enabled` / `MCP-Server aktiviert` checkbox as
Settings.

#### Scenario: The explanation
- **WHEN** the user reads the step
- **THEN** it says "Your agent adds new bottles and answers questions about your cellar. Schwips
  talks to it through its MCP server, which only programs on this Mac can reach." / "Dein Agent
  legt neue Flaschen an und beantwortet Fragen zu deinem Keller. Schwips spricht mit ihm über
  seinen MCP-Server, den nur Programme auf diesem Mac erreichen."

#### Scenario: Ticking the box
- **WHEN** the user ticks the checkbox in the guide
- **THEN** the server is on, and Settings and the sidebar show it so

#### Scenario: The server cannot start
- **WHEN** the connection for agents cannot be opened
- **THEN** the step shows the same message and `Try Again` / `Erneut versuchen` button as Settings

### Requirement: The user picks an agent
The second step SHALL ask `Which agent do you use?` / `Welchen Agenten verwendest du?` and offer
one choice of Claude Code, Claude Desktop, Codex and `Another agent` / `Anderer Agent`, with
`You can add more agents later.` / `Weitere Agenten kannst du später hinzufügen.` The later steps
SHALL show only what applies to the choice.

#### Scenario: The choices' descriptions
- **WHEN** the user looks at the choices
- **THEN** they read `In the Terminal` / `Im Terminal` (Claude Code), `The Claude app on your Mac`
  / `Die Claude-App auf deinem Mac` (Claude Desktop), `OpenAI’s agent in the Terminal` / `Der Agent
  von OpenAI im Terminal` (Codex) and `Any agent that can start a local MCP server` / `Jeder Agent,
  der einen lokalen MCP-Server starten kann` (another)

#### Scenario: Nothing picked yet
- **WHEN** the user reaches the step for the first time
- **THEN** Claude Code is selected

### Requirement: The connect step gives numbered instructions
The third step SHALL be headed `Connect <agent>` / `<agent> verbinden`, or `Connect your agent` /
`Deinen Agenten verbinden` for another agent, and give numbered instructions with the command or
button for the running copy of Schwips. Below them it SHALL read "Keep Schwips open while you use
your agent. If you move the app, add Schwips again." / "Lass Schwips geöffnet, während du deinen
Agenten verwendest. Verschiebst du die App, füge Schwips erneut hinzu."

#### Scenario: Claude Code and Codex
- **WHEN** the choice is Claude Code (or Codex)
- **THEN** the instructions are `Open Terminal.` / `Öffne das Terminal.`; `Paste this command and
  press Return:` / `Füge diesen Befehl ein und drücke die Eingabetaste:` with the command; and
  "Start a new session with “claude” (or “codex”) and ask:" / "Starte eine neue Sitzung mit
  „claude“ (oder „codex“) und frag:" with the question, naming only the chosen agent's command
- **AND** the question, here and below, is `Which wines do I have?` / `Welche Weine habe ich?`

#### Scenario: Claude Desktop
- **WHEN** the choice is Claude Desktop
- **THEN** the instructions are `Click “Add to Claude Desktop…”.` / `Klicke auf „Zu Claude Desktop
  hinzufügen…“.` with that button; `Confirm the installation in Claude.` / `Bestätige die
  Installation in Claude.`; and `Start a new chat and ask:` / `Beginne einen neuen Chat und frag:`
  with the question

#### Scenario: Without Claude Desktop
- **WHEN** the choice is Claude Desktop and it isn't installed
- **THEN** the button is disabled with `Claude Desktop isn’t installed.` / `Claude Desktop ist
  nicht installiert.`

#### Scenario: Another agent
- **WHEN** the choice is another agent
- **THEN** the instructions are "Add a local MCP server to your agent with this command, without
  arguments or key:" / "Füge deinem Agenten einen lokalen MCP-Server mit diesem Befehl hinzu, ohne
  Argumente und Schlüssel:" with the command, and `Restart the agent and ask:` / `Starte den
  Agenten neu und frag:` with the question

### Requirement: Commands and sentences are copied with one click
Every command and every sentence to say to an agent SHALL have a copy icon at its end, labelled
`Copy` / `Kopieren`, that puts it on the clipboard.

#### Scenario: Copying
- **WHEN** the user clicks the copy icon of a sentence
- **THEN** the sentence is on the clipboard and the icon shows a checkmark for a moment

### Requirement: The connect step confirms the connection
The connect step SHALL show, updating by itself, whether the chosen agent is connected:
`Waiting for <agent>…` / `Warte auf <agent>…` until then, and `<agent> is connected.` /
`<agent> ist verbunden.` with a green mark once it is. For another agent any connected agent
counts, and the waiting text is `Waiting for your agent…` / `Warte auf deinen Agenten…`.

#### Scenario: The agent shows up
- **WHEN** the user follows the instructions for Claude Code with the step open
- **THEN** the step changes to `Claude Code is connected.` without a click

#### Scenario: A different agent is connected
- **WHEN** the choice is Claude Desktop and only Claude Code is connected
- **THEN** the step still waits for Claude Desktop

#### Scenario: Server off
- **WHEN** the server is off on this step
- **THEN** it reads `The MCP server is off. Turn it on to connect.` / `Der MCP-Server ist aus.
  Schalte ihn ein, um zu verbinden.` with a `Turn On` / `Einschalten` button

### Requirement: The examples can be copied
The fourth step SHALL be headed `What you can ask` / `Was du fragen kannst`, say "Copy a sentence
into your agent, or say it in your own words." / "Kopiere einen Satz in deinen Agenten oder sag es
in eigenen Worten.", and show four groups of sentences in the app's language, each sentence with
its copy icon and each group with one line on what happens.

#### Scenario: Adding bottles
- **WHEN** the choice is not Claude Desktop
- **THEN** under `Add new bottles` / `Neue Flaschen anlegen` is `Import the label photos in
  ~/Desktop/Wine.` / `Importiere die Etikettfotos in ~/Desktop/Wein.` with "The agent reads the
  labels, researches the rest and adds the bottles." / "Der Agent liest die Etiketten, recherchiert
  den Rest und legt die Flaschen an."

#### Scenario: Adding bottles with Claude Desktop
- **WHEN** the choice is Claude Desktop
- **THEN** the sentence is `Import these label photos:` / `Importiere diese Etikettfotos:` and the
  group also says "Claude Desktop needs the files’ paths: select the photos in Finder, press ⌥⌘C
  and paste them after the sentence." / "Claude Desktop braucht die Pfade der Dateien: Markiere die
  Fotos im Finder, drücke ⌥⌘C und füge sie hinter dem Satz ein."

#### Scenario: Food pairing
- **WHEN** the user looks at `Find the right wine` / `Den passenden Wein finden`
- **THEN** it holds `Which wine goes with a salmon quiche?` / `Welcher Wein passt zu einer
  Lachsquiche?` with "It recommends from your bottles in stock, with a link to each wine." / "Er
  empfiehlt aus deinen vorrätigen Flaschen, mit einem Link zu jedem Wein."

#### Scenario: Keeping the cellar current
- **WHEN** the user looks at `Keep the cellar current` / `Den Keller aktuell halten`
- **THEN** it holds `I drank a bottle of the Riesling yesterday. Give it 4 stars.` / `Ich habe
  gestern eine Flasche vom Riesling getrunken. Gib ihm 4 Sterne.` and `The Chianti bottles are now
  on shelf B.` / `Die Chianti-Flaschen liegen jetzt in Regal B.` with "The agent finds the wine and
  makes the change. ⌘Z doesn’t undo it." / "Der Agent findet den Wein und ändert ihn. ⌘Z
  widerruft das nicht."

#### Scenario: Asking about the cellar
- **WHEN** the user looks at `Ask about your cellar` / `Nach deinem Keller fragen`
- **THEN** it holds `What should I drink soon?` / `Was sollte ich bald trinken?` and `How many
  bottles of red under €15 do I have?` / `Wie viele Flaschen Rotwein unter 15 € habe ich?` with
  `It answers from what is in your cellar.` / `Er antwortet anhand deines Bestands.`

### Requirement: The last step covers CellarTracker
The fifth step SHALL be headed `Coming from CellarTracker?` / `Du kommst von CellarTracker?` and
say "Your agent can bring over your bottles, drinking history, scores and tasting notes. Skip this
if you don’t use CellarTracker." / "Dein Agent kann deine Flaschen, getrunkenen Weine, Punkte und
Verkostungsnotizen übernehmen. Überspringe das, wenn du CellarTracker nicht nutzt." It SHALL give
numbered instructions to download the three files and hand them to the agent.

#### Scenario: Downloading the files
- **WHEN** the user follows `Sign in at cellartracker.com in your browser.` / `Melde dich im Browser
  bei cellartracker.com an.` and then `Download the three files:` / `Lade die drei Dateien
  herunter:`
- **THEN** the buttons `Bottles in Stock` / `Flaschen im Bestand`, `Consumed Bottles` /
  `Getrunkene Flaschen` and `Tasting Notes` / `Verkostungsnotizen` each open that CSV export of the
  signed-in account in the browser
- **AND** the step says "If the browser shows text instead of saving a file, save the page with
  ⌘S." / "Zeigt der Browser Text an, statt eine Datei zu sichern, sichere die Seite mit ⌘S."

#### Scenario: Handing them over
- **WHEN** the choice is not Claude Desktop
- **THEN** the third instruction is `Give your agent this sentence:` / `Gib deinem Agenten diesen
  Satz:` with `Import my CellarTracker export from my Downloads folder into Schwips.` / `Importiere
  meinen CellarTracker-Export aus meinem Download-Ordner in Schwips.` and its copy icon

#### Scenario: Handing them over to Claude Desktop
- **WHEN** the choice is Claude Desktop
- **THEN** the third instruction is `Attach the three files to a chat with this sentence:` /
  `Hänge die drei Dateien mit diesem Satz an einen Chat an:` with `Import the attached
  CellarTracker export into Schwips.` / `Importiere den angehängten CellarTracker-Export in
  Schwips.`

#### Scenario: What to expect
- **WHEN** the user reads the step
- **THEN** it also says "The agent asks before adding wines you already have, and whether to
  research missing details." / "Der Agent fragt, bevor er Weine hinzufügt, die du schon hast, und
  ob er fehlende Angaben recherchieren soll."

# wine-import Specification

## Purpose

Defines how new bottles get into the cellar: an agent researches them and imports them, with
their label photos, through the MCP server.

## Requirements

### Requirement: An agent imports researched bottles
The server SHALL let an agent import one or more bottles in one call, each with the wine's data,
the bottle's data and any number of label photos. A bottle SHALL be added to an existing wine when
the agent names its number or when its identity matches one; otherwise a new wine is created.

#### Scenario: A new wine
- **WHEN** an agent imports a bottle of a wine that is not in the cellar
- **THEN** a wine with the next number, the bottle and the photos are added, and the agent learns
  the number and link

#### Scenario: A second bottle
- **WHEN** an agent imports a bottle with the same producer, vintage, appellation, vineyard,
  name, quality level, type and grapes as a wine in the cellar
- **THEN** that wine gets the bottle and no second wine appears

### Requirement: Photos come from files on the Mac
Photos SHALL be given as full paths to image files on this Mac and stored shrunk, as today. The
app and the server SHALL NOT delete, move or change the files.

#### Scenario: Photos stay
- **WHEN** an import with three photos from `~/Desktop` succeeds
- **THEN** the wine shows the three photos and the files are still on the Desktop

#### Scenario: Missing file
- **WHEN** a path in the call names no file
- **THEN** the import fails with "The photo <path> can’t be read." / "Das Foto <path> kann nicht
  gelesen werden."

### Requirement: An import is all or nothing
When any bottle or photo of a call is invalid, nothing SHALL be saved, and the agent SHALL get a
message naming the first problem. The window SHALL show no failure.

#### Scenario: One bad bottle of three
- **WHEN** the second of three bottles has an empty producer
- **THEN** no bottle is added and the agent is told that bottle 2's producer must not be empty

### Requirement: Imports show in the window
While an import is being processed the banner above the list SHALL read `Importing: <bottles>,
<photos>` / `Wird importiert: <bottles>, <photos>`. After success it SHALL show the summary shown
today, with `Show New Wines` / `Neue Weine zeigen` when wines were created, new wines SHALL be
marked NEW, and the last-import time SHALL update. Imports SHALL NOT be undoable.

#### Scenario: Open questions
- **WHEN** an import carries two open questions
- **THEN** the summary ends with "2 open questions." / "2 offene Fragen."

### Requirement: Every agent gets the import rules
The server SHALL give agents the rules for reading and researching wines before they import: how
to group photos into bottles, the allowed values and how to choose them, canonical German-preferred
grape names, the difference between quality level and appellation, price research, recording each
value's source, and leaving an unclear value empty with an open question instead of guessing.

#### Scenario: Claude Desktop
- **WHEN** the user gives Claude Desktop the paths of label photos and asks it to import them
- **THEN** it can learn the rules from the server alone, without this repository

### Requirement: No folder or setup besides the server
The app SHALL NOT watch folders or ask for one. An empty cellar SHALL read "Switch on the MCP
server, connect your agent and ask it to import your label photos. New bottles appear here by
themselves." / "Schalte den MCP-Server ein, verbinde deinen Agenten und bitte ihn, deine
Etikettfotos zu importieren. Neue Flaschen erscheinen hier von selbst." with a `Set Up Your
Agent…` / `Agent einrichten…` button that opens the setup guide.

#### Scenario: First launch
- **WHEN** the app opens with a new, empty cellar
- **THEN** it shows the empty cellar with the setup guide's window in front, and it already knows
  the common grapes and their synonyms, so "Pinot Grigio" resolves to Grauburgunder

#### Scenario: Existing cellar
- **WHEN** a user with a cellar opens the new version
- **THEN** every wine, bottle, photo and the last-import time are as before

### Requirement: An import carries the user's rating and notes
An import SHALL accept for a wine its rating of 1 to 5 stars and the user's own notes, shown in
the window as ones the user entered. On a wine that already has a rating or notes, the import
SHALL keep the existing value, and the agent SHALL be told which wines kept theirs.

#### Scenario: A new wine with rating and notes
- **WHEN** an agent imports a bottle of a new wine with a rating of 4 and notes
- **THEN** the wine shows four stars and the notes

#### Scenario: The wine already has notes
- **WHEN** an import adds a bottle with notes to a wine that has notes and no rating
- **THEN** the notes stay as they were, the rating is set, and the agent learns that the wine kept
  its notes

#### Scenario: Rating out of range
- **WHEN** a bottle of an import carries a rating of 6
- **THEN** nothing is imported and the message names that bottle and says the rating must be
  between 1 and 5

### Requirement: The import rules cover list exports
The import rules SHALL also cover importing a list of wines, such as a CellarTracker export: one
bottle per physical bottle, in stock, drunk with its day or given away; values from the list
marked as the user's; no photos; and large lists in several calls with whole wines. Pending
purchases and bottles that left the cellar another way SHALL be left out and reported.

#### Scenario: Wines already in the cellar
- **WHEN** a list holds wines that are already in the cellar
- **THEN** the rules have the agent name them and ask the user whether those are the same bottles
  or additional ones, before importing

#### Scenario: Missing details
- **WHEN** an agent is about to import a list
- **THEN** the rules have it ask whether to research what the list lacks or to take it as it is

#### Scenario: Scores
- **WHEN** a list scores a wine on a 100-point scale
- **THEN** the rules give 95–100 five stars, 90–94 four, 85–89 three, 80–84 two and less one,
  from the newest score

#### Scenario: Tasting notes
- **WHEN** a list holds several tasting notes of a wine
- **THEN** all go into the wine's notes, newest first, each with its day and original score

#### Scenario: Another currency
- **WHEN** a list's prices are not in euros
- **THEN** the rules have the agent ask the user before converting them

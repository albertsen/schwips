# Spec Delta

## ADDED Requirements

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

## MODIFIED Requirements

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

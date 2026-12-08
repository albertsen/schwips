# agent-cellar-access Specification

## Purpose

Defines what an agent can read and change in the cellar: everything the window can do, plus the
corrections the window does not offer.

## Requirements

### Requirement: Agents find wines as the window does
Agents SHALL be able to list the wines of In Stock, Ready to Drink, Drunk and All Wines, narrowed
by search words and the window's eight filters and sorted by its six sort fields in either
direction, with the same matches and order as the window. Listing SHALL NOT change what the window
shows.

#### Scenario: Search ignores accents
- **WHEN** an agent searches for "spatburgunder"
- **THEN** it gets the wines the search field shows for the same words

#### Scenario: The window stays put
- **WHEN** an agent lists drunk wines filtered by country
- **THEN** the window keeps its list, filters, sort and selection

### Requirement: Agents read a wine in full
Agents SHALL be able to read every stored value of a wine: its facts with their sources, grapes,
description, notes, rating, links, bottles with their history, and its photos as images. Every
wine an agent receives SHALL carry its number and its `schwips://wine/<number>` link.

#### Scenario: Looking at a label
- **WHEN** an agent asks for a photo of a wine
- **THEN** it receives the picture itself, not only its file name

#### Scenario: Unknown number
- **WHEN** an agent asks for wine 999 and there is none
- **THEN** the call fails with "Wine 999 isn’t in your cellar." / "Wein 999 ist nicht in deinem
  Keller."

### Requirement: Agents can recommend from the stock
Listed wines SHALL carry what pairing needs: type, colour, taste, grapes, origin, description,
food pairing, the user's notes, rating, drinking window and bottles in stock. The server's
guidance SHALL tell agents to recommend only wines in stock, one to three of them, with a reason,
the bottle count and the link.

#### Scenario: What goes with the food
- **WHEN** the user asks an agent which wine goes best with a salmon quiche
- **THEN** the agent names wines that are in stock, each with a link that selects it in Schwips

### Requirement: Agents edit wines with the window's rules
Agents SHALL be able to set or clear every value the window edits, including notes, rating and
price, with the window's validation and error messages. A call that changes several values SHALL
save all of them or none. Changing a value that identifies a wine SHALL update how new bottles
are matched to it.

#### Scenario: Invalid value
- **WHEN** an agent sets a new region and the vintage 1850 in one call
- **THEN** the call fails with the window's message for the vintage and the region is unchanged

#### Scenario: Price
- **WHEN** an agent sets a wine's price
- **THEN** every bottle of the wine carries it

### Requirement: Agents say where a value came from
A change to a wine's facts SHALL state its source: label, research or the user. The app SHALL
record it for each changed fact and show it as for imported values.

#### Scenario: Researched drinking window
- **WHEN** an agent changes a drinking window with the source "research"
- **THEN** the window's tooltip for it says the value was researched

### Requirement: Agents correct grapes and imported facts
Agents SHALL be able to replace a wine's grapes, with their label names and percentages, and to
set or clear residual sugar, acidity, organic, vegan and the links. A new grape name SHALL be
added to the cellar's grapes, and a label name that differs SHALL be remembered as its synonym.
Agents SHALL be able to list the grapes and synonyms.

#### Scenario: Wrong grape after an import
- **WHEN** an agent replaces a wine's grapes with Grauburgunder, printed as "Pinot Grigio"
- **THEN** the window shows "Pinot Grigio" and the Grape filter offers Grauburgunder

### Requirement: Agents handle bottles as the window does
Agents SHALL be able to add a bottle, remove a bottle in stock, mark a bottle as drunk on a day,
change that day and set a bottle's location, with the window's rules and messages.

#### Scenario: Opened a bottle
- **WHEN** the user tells an agent they drank a bottle of a wine yesterday
- **THEN** its first bottle in stock is marked drunk with yesterday's date

#### Scenario: Day in the future
- **WHEN** an agent marks a bottle drunk with tomorrow's date
- **THEN** the call fails with "The date can’t be in the future." / "Das Datum darf nicht in der
  Zukunft liegen."

### Requirement: Agents add and remove photos
Agents SHALL be able to add photo files from the Mac to a wine and to remove a wine's photo. Added
photos SHALL be stored as imported ones are. The files SHALL NOT be moved or changed.

#### Scenario: Back label added later
- **WHEN** an agent adds a back-label photo to a wine
- **THEN** the wine's photo strip shows it and the file is still where it was

#### Scenario: Main photo removed
- **WHEN** an agent removes the main photo of a wine that has others
- **THEN** another photo becomes the main one

### Requirement: Agents delete a wine
Agents SHALL be able to delete a wine with its bottles, history and photos. The app SHALL NOT ask
for confirmation. The wine's number SHALL NOT be given to another wine.

#### Scenario: The selected wine is deleted
- **WHEN** an agent deletes the wine selected in the window
- **THEN** the wine leaves the lists and the detail reads `No wine selected`

#### Scenario: Old link
- **WHEN** the newest wine is deleted, another is imported and the old link is opened
- **THEN** the app says the old number isn't in the cellar

### Requirement: Destructive actions are marked
Deleting a wine, removing a bottle and removing a photo SHALL be marked to agents as destructive,
so the agent can ask the user first.

#### Scenario: Tool list
- **WHEN** an agent reads the list of tools
- **THEN** these three carry the destructive mark and the reading tools are marked read-only

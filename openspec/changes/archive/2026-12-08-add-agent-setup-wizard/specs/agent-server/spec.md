# Spec Delta

## MODIFIED Requirements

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

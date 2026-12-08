<p align="center">
  <img src="docs/icon.png" width="128" alt="Schwips icon: a glass of red wine">
</p>

<h1 align="center">Schwips</h1>

<p align="center">
  A wine cellar app for the Mac that your AI assistant fills for you.<br>
  <a href="https://github.com/albertsen/schwips/releases/latest"><b>Download</b></a> · free · macOS 27 · Apple silicon
</p>

![The Schwips window, here in German: lists and filters on the left, the wines in stock in the middle, and one wine with its facts, description, label photos and bottle on the right.](docs/screenshot.png)

## How it works

Schwips keeps your cellar. It works with an AI app you use on your Mac, such as Claude Desktop, Claude Code or Codex, so-called *agents*.

The two are connected through [MCP](https://modelcontextprotocol.io), a standard that lets an AI app use another program's functions. You write to the AI in plain language, the AI asks Schwips to look something up or change it, and you see the result in the Schwips window.

**Adding a bottle**

1. You photograph the label (front, back, capsule, as many shots as you like) and put the photos on your Mac.
2. You ask your AI app to import them.
3. The AI gets Schwips's import rules, reads the labels, searches the web for what they don't say and checks whether you already have the wine.
4. It sends the result to Schwips.
5. Schwips checks the data, counts the bottle to a wine you have or creates a new one, keeps its own copy of the photos and shows you what came in.

The AI imports without asking you to confirm first, and tells you what it was unsure about. It can misread or find wrong information, so have a look: you can correct any detail by hand.

**Who does what**

| Your AI app | Schwips |
|---|---|
| Reads the labels in your photos | Stores your wines, bottles and photos |
| Researches drinking window, grape blend and price | Checks every import and spots wines you already have |
| Recommends a wine for a dish, from what you have in stock | Shows what is in stock and what is ready to drink |
| Makes the changes you ask for in words | Lets you search, filter, edit, rate and undo by hand |

So besides importing, you can ask things like:

- *"Which wine goes with a salmon quiche?"*
- *"I drank a bottle of the Riesling yesterday. Give it 4 stars."*
- *"What should I drink soon?"*

You can browse and edit your cellar without any AI. New wines, though, only get in through your AI app, and Schwips has to be open while it works.

## Features

- **Bottle counting.** Three bottles of the same wine are one wine with a count of three. Mark one as drunk and the wine stays in your history.
- **Drinking windows.** See at a glance what is ready to drink.
- **Search, filters and sorting** by colour, grape, country, region, winery, price or rating.
- **Your own record.** Star ratings, notes, label photos and the dates you drank each bottle. Each detail also records where it came from, such as the label or research.
- **Moving from CellarTracker.** The setup guide downloads your bottles, history and tasting notes for your AI app to import.

Schwips speaks English and German. Prices are in euros.

## What you need

- A Mac with Apple silicon and **macOS 27** or later
- To add wines and get recommendations, an AI app that can use local MCP servers, such as Claude Desktop, [Claude Code](https://claude.com/claude-code) or Codex. You need your own account for it; its costs are separate from Schwips. For research it has to be able to search the web.

## Installation

1. Download `Schwips-<version>.dmg` from the [latest release](https://github.com/albertsen/schwips/releases/latest).
2. Open it and drag **Schwips** onto **Applications**.
3. Start Schwips from Applications, not from the disk image.

On first launch a setup guide opens and connects your AI app:

- **Claude Desktop:** click **Add to Claude Desktop…** and install the extension.
- **Claude Code or Codex:** copy the command shown and run it in Terminal.

Then import your first bottle:

- **Claude Code or Codex:** *"Import the label photos in ~/Desktop/Wine."*
- **Claude Desktop** needs the files' paths: write *"Import these label photos:"*, select the photos in Finder, press **⌥⌘C** and paste.

You find the guide again under **Help → Set Up Your Agent…**

Schwips doesn't check for updates. To update, replace the app in Applications with a newer download; your cellar stays. If you move the app, connect your AI app again.

## Your data

Your cellar is stored on your Mac; there is no account and no sync. The connection for AI apps is off until you turn it on, and only programs on your Mac can reach it. Your label photos and whatever the AI reads from your cellar go to that AI's provider, like anything else you give it.

The AI can also edit and delete. Its changes are not covered by Edit → Undo, so Schwips tells it to ask you before removing anything.

## Building from source

You need Xcode 27.2 and an Apple Development certificate.

```sh
git clone https://github.com/albertsen/schwips.git
cd schwips/app
make app        # builds build/Schwips.app
make test
```

Schwips is written in Swift with SwiftUI and SwiftData, without third-party dependencies. [AGENTS.md](AGENTS.md) describes the code and the other `make` targets.

## License

[MIT](LICENSE)

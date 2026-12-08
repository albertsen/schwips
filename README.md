# 🍷 Schwips

Schwips is a **Mac app** that keeps track of your wine cellar: what you own, how many bottles of each, and when each one will be at its best to drink. To add a wine, you take a photo of its label and hand it to your AI agent; it reads the label, researches anything not printed on it, and adds the bottle to your inventory through Schwips's MCP server. Open the app to browse your collection, search, filter and sort it, and see what's ready to drink.

> The app speaks English and German and follows your system language (in German you'll see "Im Bestand" for in stock, "Trinkreif jetzt" for ready to drink, and so on). There is no iPhone or iPad app yet, but Schwips is built so one can follow and share the same cellar.

![The Schwips window in German: the sidebar with the lists Im Bestand, Trinkreif, Getrunken and Alle Weine and the eight filters; the wines in stock, red and white, sorted by date added, each with its grapes, vintage, appellation, tags and bottle count; and the detail of Tenuta Trerose Palio della Rosa Riserva 2021 with its facts, description, notes, label photos and one bottle in stock.](docs/screenshot.png)

*Your cellar at a glance: the wines in stock on the left, one wine open with its facts, description, label photos and bottles.*

## 🗂️ Wines and bottles

Schwips draws a clean line between a *wine* and a *bottle*, and that's what keeps your inventory tidy. A **wine** is the product: something like *2023 Diel Riesling Burg Layer Schlossberg*, with its producer, vintage, grape varieties, region and appellation, quality tier, and an estimated drinking window. A **bottle** is one physical unit of that wine sitting on your shelf.

So if you own three bottles of the same wine, you see a single wine entry with a count of 3. Drink one, mark it as drunk, and the count drops to 2 — while the wine itself stays on record, so you can always look up what it was, rate it, jot down a note, or reorder it later. One entry per wine, a live count of bottles behind it.

## 🔌 Connecting your agent

Schwips has a built-in [MCP](https://modelcontextprotocol.io) server, so agents on the same Mac (Claude Code, Claude Desktop, Codex and others) can work with your cellar while Schwips is open.

The **setup guide** walks you through it: it turns the server on, asks which agent you use, shows the command or button for it, tells you when the agent has connected, and gives you sentences to try. It opens by itself on a fresh install; later you find it under **Help → Set Up Your Agent…**, in **Settings → MCP Server** (**Guide me through the setup…**) and on the empty cellar.

To do it by hand:

1. Open Schwips and **Settings → MCP Server**, and tick **MCP Server enabled**.
2. Under **Connect an agent**: for Claude Desktop, click **Add to Claude Desktop…** and install the extension it shows you. For Claude Code or Codex, click the copy icon next to the command and paste it into Terminal.

The server is off until you switch it on, and only programs on your Mac can reach it. While it is on, the sidebar says so. Both point to the copy of Schwips you are running, so add Schwips again if you move the app.

## 📸 How you use it, day to day

1. **Take photos** of a new bottle's label — front, back, capsule, as many as you find useful. There's no fixed number and nothing to rename.
2. **Ask your agent to import them**, giving it the files ("import the label photos on my Desktop"). It works out which photos belong to the same bottle, reads off the details, and researches anything the label doesn't spell out — the grape blend behind an appellation like "Chianti", a sensible drinking window, the current price. If it's a wine you already have, the count goes up; otherwise a new wine appears. Your files stay where they are.
3. **Look in the app.** A banner says what came in, and new wines are marked NEW. Filter, see what's ready to drink, and mark a bottle as drunk when you open it. Spotted a wrong detail? Double-click it and fix it, or tell your agent; ⌘Z undoes your own changes.

Each detail on a wine remembers whether it came straight off the label or was researched, so you always know what's a printed fact versus your agent's best-informed guess.

## 🚚 Coming from CellarTracker

The last step of the setup guide has three buttons that download your bottles in stock, consumed bottles and tasting notes from your CellarTracker account, using the browser you are signed in with; Schwips never sees your account. Give the files to your agent. It brings over the bottles and drinking history, turns 100-point scores into stars and keeps your tasting notes in the wine's notes. Before it imports, it asks whether wines you already have are the same bottles or more of them, and whether to research what the export lacks. Stars and notes you already have are never overwritten.

## 🍽️ What goes with what

Not sure which bottle to open? **Ask your agent** and describe the dish or occasion — "Lachsquiche", "pasta amatriciana", "Grillabend mit Freunden". It reads your bottles in stock, reasons about the pairing (acidity, tannin, sweetness, body — not just a keyword match on a pairing field), and recommends one to three wines with a short rationale, bottle counts, and a `schwips://` link that opens each wine in the app. Your own notes on a wine ("too young", "great with asparagus") count too.

## 🤖 What else an agent can do

Everything you can do with the cellar in the window — and more: delete a wine, correct grapes and other imported facts, and add or remove photos. An agent's changes are not on Edit → Undo, so agents are told to ask before they delete anything.

## 🍇 What it tracks for you

- **Bottle-level inventory** — how many of each wine you currently have in stock, always up to date as you add and drink.
- **Photo-driven adding** — your agent reads producer, vintage, grapes, region, appellation, and quality classification from the label, and fills in the rest with web research.
- **Smart matching** — when a new bottle is one you already own (same producer, vintage, vineyard, grapes, and so on), Schwips recognizes it and increments the count.
- **Drinking windows** — each wine gets an estimated window based on its quality tier. A simple Gutswein is ready to enjoy soon after release, while a Großes Gewächs or grand-cru-style wine wants years to come into its own. Each wine is flagged **Ready to Drink** or **Not Ready Yet**, and the Ready to Drink list shows only what's ready now.
- **Lists, search, filters, sorting** — In Stock, Ready to Drink, Drunk and All Wines; search by name, grape, region or food pairing; filter by colour, type, grape, country, region, winery, price or rating; sort by winery, vintage, price, rating, drinking window or date added.
- **Ratings, notes and history** — rate a wine with one to five stars, keep your own notes on it, and see when you drank each bottle.
- **Label photos** — every bottle's label photos stay with the wine; click one to see it large.
- **Pairing recommendations** — your agent suggests wines from your own stock for a given dish or occasion, with reasoning and links.

## 💻 System requirements

- **To run it:** a Mac with Apple silicon on **macOS 27** or later. Your cellar stays on that Mac; there's no iCloud sync yet.
- **To add bottles and get recommendations:** an agent that can use local MCP servers, such as [Claude Code](https://claude.com/claude-code), Claude Desktop or Codex.
- **To build it:** **Xcode 27.2** (Swift 6.4) and an Apple Development signing certificate, which Xcode creates for your Apple account under *Settings › Accounts*. There's no download; you build the app yourself.
- **Disk space:** label photos are stored shrunk to about 0.8 MB each, so a cellar of 50 wines with a few photos per wine takes around 100 MB.

## 🛠️ Tech stack

Schwips is a native **SwiftUI** app for macOS 27, written in Swift 6 with **SwiftData** as its store, structured so iCloud sync and an iOS app can be added later. The MCP server is part of the app; there are no third-party dependencies, and only your agent is needed for importing and recommending.

## 🚀 Installing

See the system requirements above.

```sh
git clone <this-repo>
cd schwips/app
make app            # builds build/Schwips.app
make install        # optional: copies it to /Applications
open build/Schwips.app
```

On first launch the cellar is empty and the setup guide opens; connect your agent and ask it to import your label photos.

## 📋 Useful commands

Run these in `app/`:

| Command | What it does |
|---|---|
| `make app` | Build and sign `build/Schwips.app` |
| `make install` | Copy the app to `/Applications` |
| `make test` | Run the tests |
| `make strings` | Collect new texts into the English/German string catalog |
| `make icon` | Redraw the app icon |

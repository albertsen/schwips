import Foundation

/// Every sentence an agent receives outside a tool's own description: the
/// errors, the connection messages and the instructions sent with `initialize`.
/// Agents get the app's language like the window does, so these are catalog
/// keys. In the test runner (no catalog) the values are the English keys.
public struct AgentMessages: Sendable {
    public var locale: Locale

    public init(locale: Locale = .current) {
        self.locale = locale
    }

    // MARK: Connection

    public var notOpen: String {
        String(localized: "Schwips isn’t open. Open Schwips and try again.", locale: locale)
    }

    public var off: String {
        String(localized: "Schwips’s MCP server is off. Turn on “MCP Server enabled” in Schwips’s Settings → MCP Server.", locale: locale)
    }

    /// The app quit before it answered a call that changes the cellar.
    public var lostDuringChange: String {
        String(localized: "Schwips isn’t open. Open Schwips and check what was saved before you try again.", locale: locale)
    }

    public var tooLarge: String {
        String(localized: "This call is too large. Send fewer photos at once.", locale: locale)
    }

    /// What Claude Desktop shows about the extension before installing it.
    public var extensionDescription: String {
        String(localized: "Your wine cellar in Schwips: recommend wines, import new bottles and keep the inventory.", locale: locale)
    }

    /// Sent with `initialize`: what Schwips is and how to recommend from it.
    /// Claude Code cuts instructions at about 2,000 characters, so the import
    /// rules are a tool (`get_import_guide`).
    public var instructions: String {
        String(localized: "agent.instructions", defaultValue: """
        Schwips is the user’s wine cellar on this Mac. A wine is the product, a bottle one physical unit of it. Every wine has a number and a link schwips://wine/<number> that selects it in Schwips; give the link whenever you name a wine of theirs.

        Recommending a wine for a dish or an occasion: read the stock with list_wines every time, never from memory, and recommend only wines in stock. Judge by acidity, tannin, sweetness, body and aroma, not only by the food_pairing field, though a match there is a strong signal. Heed the user’s notes and ratings. Hearty, fatty, grilled or tomato dishes suit fuller reds with acidity; fish, seafood and creamy or egg dishes suit dry whites, rosé or sparkling wine; spicy Asian food suits some residual sweetness (Kabinett, off-dry); with cheese go by age and firmness; for an occasion go by style. Name one to three wines, best first, each with one sentence of reason, the number of bottles in stock and its link. Mention a match in food_pairing, and if several fit about equally, say which you favour and why.

        Before importing bottles, call get_import_guide and follow it.

        Your changes are not on Edit → Undo in Schwips: ask the user before you delete a wine or remove a bottle or a photo.
        """, locale: locale)
    }

    // MARK: Settings → MCP Server

    public var statusOff: String { String(localized: "Off", locale: locale) }
    public var statusOn: String { String(localized: "On", locale: locale) }
    public var statusProblem: String { String(localized: "Can’t start the MCP server", locale: locale) }
    /// "None yet" for a change; German says it differently than for an import.
    public var noChangeYet: String {
        String(localized: "agent.noChangeYet", defaultValue: "None yet", locale: locale)
    }

    /// "21 Nov 2026, 14:02 · Add Bottle: “Diel Eierfels 2023”".
    public func lastChange(_ change: AgentChange, at date: Date) -> String {
        let when = CellarFormatting(locale: locale).fullDayAndTime(date)
        guard let subject = change.subject else {
            return String(localized: "\(when) · \(change.action)", locale: locale)
        }
        return String(localized: "\(when) · \(change.action): “\(subject)”", locale: locale)
    }

    // MARK: Calls

    public func unknownArgument(_ name: String) -> String {
        String(localized: "There is no argument “\(name)”.", locale: locale)
    }

    public func unknownWine(_ number: Int) -> String {
        String(localized: "Wine \(String(number)) isn’t in your cellar.", locale: locale)
    }

    public func unknownBottle(wine number: Int) -> String {
        String(localized: "Wine \(String(number)) has no bottle with that id.", locale: locale)
    }

    public func unknownPhoto(wine number: Int) -> String {
        String(localized: "Wine \(String(number)) has no photo with that id.", locale: locale)
    }

    public func noPhotos(wine number: Int) -> String {
        String(localized: "Wine \(String(number)) has no photos.", locale: locale)
    }

    public func noBottleInStock(wine number: Int) -> String {
        String(localized: "Wine \(String(number)) has no bottle in stock.", locale: locale)
    }

    public var onlyInStockCanBeDrunk: String {
        String(localized: "Only a bottle in stock can be marked as drunk.", locale: locale)
    }

    public var onlyInStockCanBeRemoved: String {
        String(localized: "Only a bottle in stock can be removed.", locale: locale)
    }

    public var onlyDrunkHasADate: String {
        String(localized: "Only a drunk bottle has a drunk date.", locale: locale)
    }

    /// A path that names no readable file.
    public func photoUnreadable(_ path: String) -> String {
        String(localized: "The photo \(path) can’t be read.", locale: locale)
    }

    public func unknownTool(_ name: String) -> String {
        String(localized: "There is no tool “\(name)”.", locale: locale)
    }
}

import Foundation

/// The setup guide opens by itself once, on a fresh install: an empty cellar,
/// an MCP server never switched on or off, and no earlier opening.
public enum SetupGuideLaunch {
    /// Set when the guide has opened by itself, per Mac.
    public static let shownKey = "agentSetupShown"

    /// `serverSetting` is the stored checkbox of Settings → MCP Server. It is
    /// only written when the user changes it, so nil means never switched.
    public static func opensGuide(isCellarEmpty: Bool, serverSetting: Bool?, wasShown: Bool) -> Bool {
        isCellarEmpty && serverSetting == nil && !wasShown
    }
}

/// The agents the setup guide offers, and `another` for any other.
public enum SetupAgent: String, CaseIterable, Sendable {
    case claudeCode, claudeDesktop, codex, another

    /// What the agent calls itself in `initialize`: the title, which the helper
    /// prefers, and the name. Claude Code's were recorded (2.1.339); Claude
    /// Desktop's are from its code and logs (`claude-ai` is the older one);
    /// Codex's are the ones in its source (0.174.0).
    var clientNames: [String] {
        switch self {
        case .claudeCode: ["Claude Code", "claude-code"]
        case .claudeDesktop: ["claude-ai", "claude-desktop-3p"]
        case .codex: ["Codex", "codex-mcp-client"]
        case .another: []
        }
    }

    /// Whether a connected client of this name is this agent. Any is `another`.
    public func matches(_ clientName: String) -> Bool {
        // Claude Desktop names its client of a local server after the server,
        // such as `local-agent-mode-Schwips`.
        if self == .claudeDesktop, clientName.lowercased().hasPrefix("local-agent-mode-") { return true }
        return self == .another || clientNames.contains { $0.caseInsensitiveCompare(clientName) == .orderedSame }
    }
}

/// CellarTracker's CSV exports of the signed-in account. A signed-in browser
/// may leave user and password out, so Schwips never sees them.
public enum CellarTrackerExport: String, CaseIterable, Sendable {
    case inventory = "Inventory"
    case consumed = "Consumed"
    case notes = "Notes"

    public var url: URL {
        URL(string: "https://www.cellartracker.com/xlquery.asp?Format=csv&Table=\(rawValue)")!
    }
}

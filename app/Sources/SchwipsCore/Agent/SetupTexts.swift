import Foundation

/// One numbered instruction of the setup guide, with what it offers below.
public struct SetupInstruction: Equatable, Sendable {
    public enum Offer: Equatable, Sendable {
        /// A line for the Terminal or a settings field, to copy.
        case command(String)
        /// A sentence for the agent, to copy.
        case sentence(String)
        case claudeDesktopButton
        case cellarTrackerDownloads
    }

    public var text: String
    public var offer: Offer?

    public init(_ text: String, offer: Offer? = nil) {
        self.text = text
        self.offer = offer
    }
}

/// Sentences to say to an agent, and what happens then.
public struct SetupExampleGroup: Equatable, Sendable {
    public var title: String
    public var sentences: [String]
    public var explanation: String
    /// Something to know before saying them.
    public var tip: String?
}

/// The setup guide's texts that depend on the chosen agent or hold what the
/// user copies, as catalog keys, so tests can check both languages.
public struct SetupTexts: Sendable {
    public var locale: Locale

    public init(locale: Locale = .current) {
        self.locale = locale
    }

    // MARK: Picking an agent

    /// The product's name, except for `another`.
    public func name(of agent: SetupAgent) -> String {
        switch agent {
        case .claudeCode: "Claude Code"
        case .claudeDesktop: "Claude Desktop"
        case .codex: "Codex"
        case .another: String(localized: "Another agent", locale: locale)
        }
    }

    public func summary(of agent: SetupAgent) -> String {
        switch agent {
        case .claudeCode: String(localized: "In the Terminal", locale: locale)
        case .claudeDesktop: String(localized: "The Claude app on your Mac", locale: locale)
        case .codex: String(localized: "OpenAI’s agent in the Terminal", locale: locale)
        case .another: String(localized: "Any agent that can start a local MCP server", locale: locale)
        }
    }

    // MARK: Connecting

    public func connectHeading(_ agent: SetupAgent) -> String {
        agent == .another
            ? String(localized: "Connect your agent", locale: locale)
            : String(localized: "Connect \(name(of: agent))", locale: locale)
    }

    /// `lines` are those of the running copy of Schwips.
    public func connectInstructions(_ agent: SetupAgent, lines: AgentSetupLines) -> [SetupInstruction] {
        switch agent {
        case .claudeCode: terminalInstructions(command: lines.claudeCode, program: "claude")
        case .codex: terminalInstructions(command: lines.codex, program: "codex")
        case .claudeDesktop: [
            SetupInstruction(String(localized: "Click “Add to Claude Desktop…”.", locale: locale), offer: .claudeDesktopButton),
            SetupInstruction(String(localized: "Confirm the installation in Claude.", locale: locale)),
            SetupInstruction(String(localized: "Start a new chat and ask:", locale: locale), offer: firstQuestion),
        ]
        case .another: [
            SetupInstruction(
                String(localized: "Add a local MCP server to your agent with this command, without arguments or key:", locale: locale),
                offer: .command(lines.helperPath)
            ),
            SetupInstruction(String(localized: "Restart the agent and ask:", locale: locale), offer: firstQuestion),
        ]
        }
    }

    private func terminalInstructions(command: String, program: String) -> [SetupInstruction] {
        [
            SetupInstruction(String(localized: "Open Terminal.", locale: locale)),
            SetupInstruction(String(localized: "Paste this command and press Return:", locale: locale), offer: .command(command)),
            SetupInstruction(String(localized: "Start a new session with “\(program)” and ask:", locale: locale), offer: firstQuestion),
        ]
    }

    /// The question that shows the connection works.
    private var firstQuestion: SetupInstruction.Offer {
        .sentence(String(localized: "Which wines do I have?", locale: locale))
    }

    public func waiting(for agent: SetupAgent) -> String {
        agent == .another
            ? String(localized: "Waiting for your agent…", locale: locale)
            : String(localized: "Waiting for \(name(of: agent))…", locale: locale)
    }

    /// For `another`, which any client satisfies, the one that connected is
    /// named.
    public func connected(_ agent: SetupAgent, clientName: String) -> String {
        let known = SetupAgent.allCases.first { $0 != .another && $0.matches(clientName) }
        let shown = agent == .another ? known.map(name(of:)) ?? clientName : name(of: agent)
        return String(localized: "\(shown) is connected.", locale: locale)
    }

    // MARK: Examples

    /// Claude Desktop takes no folder: it needs the photos' paths.
    public func exampleGroups(for agent: SetupAgent) -> [SetupExampleGroup] {
        let isDesktop = agent == .claudeDesktop
        return [
            SetupExampleGroup(
                title: String(localized: "Add new bottles", locale: locale),
                sentences: [
                    isDesktop
                        ? String(localized: "Import these label photos:", locale: locale)
                        : String(localized: "Import the label photos in ~/Desktop/Wine.", locale: locale),
                ],
                explanation: String(localized: "The agent reads the labels, researches the rest and adds the bottles.", locale: locale),
                tip: isDesktop
                    ? String(localized: "Claude Desktop needs the files’ paths: select the photos in Finder, press ⌥⌘C and paste them after the sentence.", locale: locale)
                    : nil
            ),
            SetupExampleGroup(
                title: String(localized: "Find the right wine", locale: locale),
                sentences: [String(localized: "Which wine goes with a salmon quiche?", locale: locale)],
                explanation: String(localized: "It recommends from your bottles in stock, with a link to each wine.", locale: locale)
            ),
            SetupExampleGroup(
                title: String(localized: "Keep the cellar current", locale: locale),
                sentences: [
                    String(localized: "I drank a bottle of the Riesling yesterday. Give it 4 stars.", locale: locale),
                    String(localized: "The Chianti bottles are now on shelf B.", locale: locale),
                ],
                explanation: String(localized: "The agent finds the wine and makes the change. ⌘Z doesn’t undo it.", locale: locale)
            ),
            SetupExampleGroup(
                title: String(localized: "Ask about your cellar", locale: locale),
                sentences: [
                    String(localized: "What should I drink soon?", locale: locale),
                    String(localized: "How many bottles of red under €15 do I have?", locale: locale),
                ],
                explanation: String(localized: "It answers from what is in your cellar.", locale: locale)
            ),
        ]
    }

    // MARK: CellarTracker

    public func title(of export: CellarTrackerExport) -> String {
        switch export {
        case .inventory: String(localized: "Bottles in Stock", locale: locale)
        case .consumed: String(localized: "Consumed Bottles", locale: locale)
        case .notes: String(localized: "Tasting Notes", locale: locale)
        }
    }

    /// Claude Desktop gets the files attached; other agents find them.
    public func cellarTrackerInstructions(for agent: SetupAgent) -> [SetupInstruction] {
        let handOver = agent == .claudeDesktop
            ? SetupInstruction(
                String(localized: "Attach the three files to a chat with this sentence:", locale: locale),
                offer: .sentence(String(localized: "Import the attached CellarTracker export into Schwips.", locale: locale))
            )
            : SetupInstruction(
                String(localized: "Give your agent this sentence:", locale: locale),
                offer: .sentence(String(localized: "Import my CellarTracker export from my Downloads folder into Schwips.", locale: locale))
            )
        return [
            SetupInstruction(String(localized: "Sign in at cellartracker.com in your browser.", locale: locale)),
            SetupInstruction(String(localized: "Download the three files:", locale: locale), offer: .cellarTrackerDownloads),
            handOver,
        ]
    }
}

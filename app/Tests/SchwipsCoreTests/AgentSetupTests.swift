import Foundation
import Testing
@testable import SchwipsCore

struct SetupGuideLaunchTests {
    @Test func opensOnAFreshInstall() {
        #expect(SetupGuideLaunch.opensGuide(isCellarEmpty: true, serverSetting: nil, wasShown: false))
    }

    @Test func staysClosedWithAFilledCellar() {
        #expect(!SetupGuideLaunch.opensGuide(isCellarEmpty: false, serverSetting: nil, wasShown: false))
    }

    @Test(arguments: [true, false])
    func staysClosedOnceTheServerWasSwitched(setting: Bool) {
        #expect(!SetupGuideLaunch.opensGuide(isCellarEmpty: true, serverSetting: setting, wasShown: false))
    }

    @Test func opensOnlyOnce() {
        #expect(!SetupGuideLaunch.opensGuide(isCellarEmpty: true, serverSetting: nil, wasShown: true))
    }
}

struct SetupAgentTests {
    /// The `clientInfo` each agent sent in `initialize`, as the app gets it
    /// from the helper's hello.
    private func name(_ clientInfo: String) throws -> String {
        let sent = AgentClientInfo(json: try JSONValue.decode(Data(clientInfo.utf8)))
        let hello = JSONRPCMessage.request(id: .number(1), method: AgentLink.hello, params: sent.json).line
        return try #require(AgentLink.readHello(hello)).client.name
    }

    @Test func theRecordedNamesMatchTheirAgentOnly() throws {
        let recorded: [(SetupAgent, String)] = [
            (.claudeCode, #"{"name":"claude-code","title":"Claude Code","version":"2.1.339"}"#),
            (.claudeDesktop, #"{"name":"claude-ai","version":"0.1.0"}"#),
            (.claudeDesktop, #"{"name":"local-agent-mode-Schwips","version":"1.0.0"}"#),
            (.claudeDesktop, #"{"name":"claude-desktop-3p","version":"1.0.0"}"#),
            (.codex, #"{"name":"codex-mcp-client","title":"Codex","version":"0.174.0"}"#),
        ]
        for (agent, clientInfo) in recorded {
            let name = try name(clientInfo)
            #expect(SetupAgent.allCases.filter { $0.matches(name) } == [agent, .another], "\(name)")
        }
    }

    @Test func caseAndAMissingTitleDontMatter() {
        #expect(SetupAgent.claudeCode.matches("CLAUDE-CODE"))
        #expect(SetupAgent.codex.matches("codex-mcp-client"))
        #expect(SetupAgent.claudeDesktop.matches("Claude-AI"))
    }

    @Test func anUnknownNameIsOnlyAnotherAgent() {
        #expect(SetupAgent.allCases.filter { $0.matches("Cursor") } == [.another])
    }

    @Test func anotherNamesTheAgentThatConnected() {
        let texts = SetupTexts()
        #expect(texts.connected(.another, clientName: "claude-ai") == "Claude Desktop is connected.")
        #expect(texts.connected(.another, clientName: "Cursor") == "Cursor is connected.")
        #expect(texts.connected(.codex, clientName: "codex-mcp-client") == "Codex is connected.")
        #expect(texts.connected(.another, clientName: "local-agent-mode-Schwips") == "Claude Desktop is connected.")
    }
}

struct SetupTextsTests {
    private let texts = SetupTexts()
    private let lines = AgentSetupLines(helperPath: "/Applications/Schwips.app/Contents/MacOS/schwips-mcp")

    /// The catalog key of a text; a name filled into it stands as %@ there.
    private func germanText(_ text: String, filledIn: [String] = []) throws -> String {
        try german(filledIn.reduce(text) { $0.replacingOccurrences(of: $1, with: "%@") })
    }

    @Test(arguments: SetupAgent.allCases)
    func everyAgentHasItsInstructionsInBothLanguages(agent: SetupAgent) throws {
        let instructions = texts.connectInstructions(agent, lines: lines)
        #expect(instructions.count >= 2)
        for instruction in instructions {
            let program = instruction.text.hasPrefix("Start a new session") ? [agent == .codex ? "codex" : "claude"] : []
            #expect(try !germanText(instruction.text, filledIn: program).isEmpty)
        }
        if agent != .another {
            #expect(try germanText(texts.connectHeading(agent), filledIn: [texts.name(of: agent)]) == "%@ verbinden")
            #expect(try germanText(texts.waiting(for: agent), filledIn: [texts.name(of: agent)]) == "Warte auf %@…")
        } else {
            #expect(try german(texts.connectHeading(agent)) == "Deinen Agenten verbinden")
            #expect(try german(texts.waiting(for: agent)) == "Warte auf deinen Agenten…")
            #expect(try german(texts.name(of: agent)) == "Anderer Agent")
        }
        #expect(try !german(texts.summary(of: agent)).isEmpty)
        #expect(try german("%@ is connected.") == "%@ ist verbunden.")
    }

    @Test func eachAgentGetsItsOwnCommand() {
        func offers(_ agent: SetupAgent) -> [SetupInstruction.Offer] {
            texts.connectInstructions(agent, lines: lines).compactMap(\.offer)
        }
        let question = SetupInstruction.Offer.sentence("Which wines do I have?")
        #expect(offers(.claudeCode) == [.command("claude mcp add --scope user schwips -- \(lines.helperPath)"), question])
        #expect(offers(.codex) == [.command("codex mcp add schwips -- \(lines.helperPath)"), question])
        #expect(offers(.claudeDesktop) == [.claudeDesktopButton, question])
        #expect(offers(.another) == [.command(lines.helperPath), question])
        #expect(texts.connectInstructions(.codex, lines: lines).last?.text.contains("“codex”") == true)
        #expect(texts.connectInstructions(.codex, lines: lines).last?.text.contains("claude") == false)
    }

    @Test func theFirstQuestionIsInBothLanguages() throws {
        #expect(try german("Which wines do I have?") == "Welche Weine habe ich?")
    }

    /// The button the instruction quotes carries the same text.
    @Test func theQuotedButtonNameMatchesTheButton() throws {
        #expect(texts.connectInstructions(.claudeDesktop, lines: lines).first?.text == "Click “Add to Claude Desktop…”.")
        #expect(try german("Click “Add to Claude Desktop…”.").contains("„\(german("Add to Claude Desktop…"))“"))
    }

    @Test(arguments: SetupAgent.allCases)
    func theExamplesAreInBothLanguages(agent: SetupAgent) throws {
        let groups = texts.exampleGroups(for: agent)
        #expect(groups.map(\.sentences.count) == [1, 1, 2, 2])
        for group in groups {
            for text in [group.title, group.explanation] + group.sentences + [group.tip].compactMap({ $0 }) {
                #expect(try !german(text).isEmpty)
            }
        }
    }

    @Test func claudeDesktopImportsPhotosByPath() throws {
        let desktop = try #require(texts.exampleGroups(for: .claudeDesktop).first)
        #expect(desktop.sentences == ["Import these label photos:"])
        #expect(desktop.tip?.contains("⌥⌘C") == true)
        for agent in [SetupAgent.claudeCode, .codex, .another] {
            let group = try #require(texts.exampleGroups(for: agent).first)
            #expect(group.sentences == ["Import the label photos in ~/Desktop/Wine."])
            #expect(group.tip == nil)
        }
        #expect(try german("Import the label photos in ~/Desktop/Wine.") == "Importiere die Etikettfotos in ~/Desktop/Wein.")
    }

    @Test(arguments: SetupAgent.allCases)
    func theCellarTrackerInstructionsAreInBothLanguages(agent: SetupAgent) throws {
        let instructions = texts.cellarTrackerInstructions(for: agent)
        #expect(instructions.count == 3)
        #expect(instructions[1].offer == .cellarTrackerDownloads)
        guard case .sentence(let sentence) = instructions[2].offer else {
            Issue.record("no sentence")
            return
        }
        #expect(sentence.contains(agent == .claudeDesktop ? "attached" : "Downloads folder"))
        for text in instructions.map(\.text) + [sentence] + CellarTrackerExport.allCases.map(texts.title(of:)) {
            #expect(try !german(text).isEmpty)
        }
    }

    @Test func theExportAddresses() {
        #expect(CellarTrackerExport.allCases.map(\.url.absoluteString) == [
            "https://www.cellartracker.com/xlquery.asp?Format=csv&Table=Inventory",
            "https://www.cellartracker.com/xlquery.asp?Format=csv&Table=Consumed",
            "https://www.cellartracker.com/xlquery.asp?Format=csv&Table=Notes",
        ])
    }
}

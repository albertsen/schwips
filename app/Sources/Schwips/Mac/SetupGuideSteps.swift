import SwiftUI
import SchwipsCore

// Mac-only: what the five steps of the setup guide show below their heading.

/// The checkbox of Settings → MCP Server, and its message when the server
/// cannot start.
struct SetupServerStep: View {
    @Environment(AgentServer.self) private var server
    @Environment(\.locale) private var locale

    var body: some View {
        Text("Your agent adds new bottles and answers questions about your cellar. Schwips talks to it through its MCP server, which only programs on this Mac can reach.")
            .fixedSize(horizontal: false, vertical: true)
        Toggle("MCP Server enabled", isOn: Binding(get: { server.isEnabled }, set: { server.setEnabled($0) }))
            .toggleStyle(.checkbox)
        if server.status == .problem {
            VStack(alignment: .leading, spacing: 8) {
                Label {
                    Text(verbatim: AgentMessages(locale: locale).statusProblem).fontWeight(.semibold)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                .foregroundStyle(Theme.error)
                Text("The connection for agents couldn’t be opened. Agents can’t use the cellar until it starts.")
                    .fixedSize(horizontal: false, vertical: true)
                Button("Try Again") { server.retry() }
            }
        }
    }
}

struct SetupAgentStep: View {
    @Binding var agent: SetupAgent
    @Environment(\.locale) private var locale

    var body: some View {
        let texts = SetupTexts(locale: locale)
        Picker(selection: $agent) {
            ForEach(SetupAgent.allCases, id: \.self) { choice in
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: texts.name(of: choice))
                    Text(verbatim: texts.summary(of: choice))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 8)
                .tag(choice)
            }
        } label: {
            EmptyView()
        }
        .pickerStyle(.radioGroup)
        .labelsHidden()
        Text("You can add more agents later.")
            .font(.callout)
            .foregroundStyle(.secondary)
    }
}

/// How to add Schwips to the chosen agent, and whether it has connected.
struct SetupConnectStep: View {
    let agent: SetupAgent
    @Environment(AgentServer.self) private var server
    @Environment(\.locale) private var locale
    /// The agent that showed up. It stays while the step is open, even when the
    /// agent disconnects again.
    @State private var connectedName: String?

    var body: some View {
        let texts = SetupTexts(locale: locale)
        SetupInstructionList(instructions: texts.connectInstructions(agent, lines: AgentSetupLines(bundleURL: Bundle.main.bundleURL)))
        Text("Keep Schwips open while you use your agent. If you move the app, add Schwips again.")
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        status(texts)
            .padding(.top, 4)
            .onChange(of: server.connectedNames, initial: true) { _, names in
                if connectedName == nil { connectedName = names.first(where: agent.matches) }
            }
    }

    @ViewBuilder
    private func status(_ texts: SetupTexts) -> some View {
        if !server.isEnabled {
            HStack(spacing: 10) {
                Text("The MCP server is off. Turn it on to connect.")
                    .fixedSize(horizontal: false, vertical: true)
                Button("Turn On") { server.setEnabled(true) }
            }
        } else if let connectedName {
            Label {
                Text(verbatim: texts.connected(agent, clientName: connectedName)).fontWeight(.semibold)
            } icon: {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.success)
            }
        } else {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(verbatim: texts.waiting(for: agent)).foregroundStyle(.secondary)
            }
        }
    }
}

struct SetupExamplesStep: View {
    let agent: SetupAgent
    @Environment(\.locale) private var locale

    var body: some View {
        Text("Copy a sentence into your agent, or say it in your own words.")
            .fixedSize(horizontal: false, vertical: true)
        ForEach(SetupTexts(locale: locale).exampleGroups(for: agent), id: \.title) { group in
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: group.title).font(.headline)
                ForEach(group.sentences, id: \.self) { CopyableSentence(sentence: $0) }
                note(group.explanation)
                if let tip = group.tip { note(tip) }
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(verbatim: text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct SetupCellarTrackerStep: View {
    let agent: SetupAgent
    @Environment(\.locale) private var locale

    var body: some View {
        Text("Your agent can bring over your bottles, drinking history, scores and tasting notes. Skip this if you don’t use CellarTracker.")
            .fixedSize(horizontal: false, vertical: true)
        SetupInstructionList(instructions: SetupTexts(locale: locale).cellarTrackerInstructions(for: agent))
        Text("The agent asks before adding wines you already have, and whether to research missing details.")
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Numbered instructions, each with its command, sentence or buttons below.
private struct SetupInstructionList: View {
    let instructions: [SetupInstruction]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(instructions.enumerated()), id: \.offset) { index, instruction in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(verbatim: "\(index + 1).")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 8) {
                        Text(verbatim: instruction.text)
                            .fixedSize(horizontal: false, vertical: true)
                        if let offer = instruction.offer { view(for: offer) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    @ViewBuilder
    private func view(for offer: SetupInstruction.Offer) -> some View {
        switch offer {
        case .command(let line): AgentSetupLine(line: line, wraps: true)
        case .sentence(let sentence): CopyableSentence(sentence: sentence)
        case .claudeDesktopButton: ClaudeDesktopButton(helperPath: AgentSetupLines(bundleURL: Bundle.main.bundleURL).helperPath)
        case .cellarTrackerDownloads: CellarTrackerDownloads()
        }
    }
}

/// Opens each export in the browser, which is signed in to CellarTracker.
private struct CellarTrackerDownloads: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.locale) private var locale

    var body: some View {
        HStack {
            ForEach(CellarTrackerExport.allCases, id: \.self) { export in
                Button(SetupTexts(locale: locale).title(of: export)) { openURL(export.url) }
            }
        }
        Text("If the browser shows text instead of saving a file, save the page with ⌘S.")
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

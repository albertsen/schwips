import SwiftData
import SwiftUI
import SchwipsCore

// Mac-only: agents connect to the Mac app; iOS has no server.

/// The Settings window: one tab, MCP Server.
struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("MCP Server", systemImage: "powerplug") {
                AgentsSettingsPane()
            }
        }
        .frame(width: 620)
    }
}

/// Settings › MCP Server: the checkbox, the server's status, and the lines that
/// add Schwips to an agent.
struct AgentsSettingsPane: View {
    @Environment(AgentServer.self) private var server
    @Environment(\.locale) private var locale
    @Environment(\.openWindow) private var openWindow
    @Query(filter: #Predicate<ImportRecord> { $0.statusRaw == "imported" }, sort: \ImportRecord.finishedAt, order: .reverse)
    private var imports: [ImportRecord]
    @State private var showsHelp = false

    private var messages: AgentMessages { AgentMessages(locale: locale) }
    private var lines: AgentSetupLines { AgentSetupLines(bundleURL: Bundle.main.bundleURL) }

    private static let labelWidth: CGFloat = 110

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            serverSection
            connectSection
        }
        .padding(24)
        .frame(width: 620, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .sheet(isPresented: $showsHelp) { AgentsHelpSheet(lines: lines) }
    }

    // MARK: MCP Server

    private var serverSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("MCP Server").font(.headline)
            Toggle("MCP Server enabled", isOn: Binding(get: { server.isEnabled }, set: { server.setEnabled($0) }))
                .toggleStyle(.checkbox)
            Text("While Schwips is open, an agent such as Claude or Codex can do what you can do in the app, and more: recommend wines, import new bottles with their label photos, and edit or delete wines.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, 22)
            statusBox
            if server.status == .problem {
                HStack {
                    Spacer()
                    Button("Try Again") { server.retry() }
                }
            } else if server.status == .on, server.connectedCount == 0 {
                Text("Add Schwips to your agent below, then ask it about your wines.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var statusBox: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 6) {
            GridRow {
                label("Status")
                HStack(spacing: 6) {
                    Circle().fill(statusColor).frame(width: 8, height: 8).accessibilityHidden(true)
                    Text(verbatim: statusText)
                }
                .fontWeight(.semibold)
                .foregroundStyle(statusColor)
            }
            if server.status == .problem {
                GridRow {
                    label("Problem")
                    Text("The connection for agents couldn’t be opened. Agents can’t use the cellar until it starts.")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            GridRow {
                label("Connected")
                Text(server.status == .on ? server.connectedCount : 0, format: .number)
            }
            GridRow {
                label("Last change")
                if let last = server.lastChange {
                    Text(verbatim: messages.lastChange(last.change, at: last.date))
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(verbatim: messages.noChangeYet).foregroundStyle(.secondary)
                }
            }
            GridRow {
                label("Last import")
                if let last = imports.first {
                    Text("\(CellarFormatting(locale: locale).fullDayAndTime(last.finishedAt)) · \(WineText.bottles(last.bottleCount))")
                } else {
                    Text("None yet").foregroundStyle(.secondary)
                }
            }
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(server.status == .problem ? Theme.error.opacity(0.4) : Color.secondary.opacity(0.25))
        }
        .accessibilityElement(children: .contain)
    }

    private var statusText: String {
        switch server.status {
        case .off: messages.statusOff
        case .on: messages.statusOn
        case .problem: messages.statusProblem
        }
    }

    private var statusColor: Color {
        switch server.status {
        case .off: .secondary
        case .on: Theme.success
        case .problem: Theme.error
        }
    }

    private func label(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .foregroundStyle(.secondary)
            .frame(width: Self.labelWidth, alignment: .trailing)
            .gridColumnAlignment(.trailing)
    }

    // MARK: Connect an agent

    private var connectSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Connect an agent").font(.headline)
            Text("Add Schwips to your agent once. It connects by itself whenever Schwips is open.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                setupRow("Claude Code", lines.claudeCode)
                GridRow(alignment: .firstTextBaseline) {
                    agentName("Claude Desktop")
                    ClaudeDesktopButton(helperPath: lines.helperPath)
                }
                setupRow("Codex", lines.codex)
            }
            VStack(alignment: .leading, spacing: 6) {
                Button("Guide me through the setup…") { openWindow(id: SetupGuideScene.id) }
                Button("How to connect other agents…") { showsHelp = true }
            }
            .buttonStyle(.link)
            .font(.callout)
            .padding(.leading, Self.labelWidth + 10)
        }
    }

    private func setupRow(_ name: String, _ line: String) -> some View {
        GridRow {
            agentName(name)
            AgentSetupLine(line: line)
        }
    }

    private func agentName(_ name: String) -> some View {
        Text(verbatim: name)
            .frame(width: Self.labelWidth, alignment: .trailing)
            .gridColumnAlignment(.trailing)
    }
}

/// How to connect other agents: what any MCP client needs.
private struct AgentsHelpSheet: View {
    var lines: AgentSetupLines
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Connect Other Agents").font(.headline)
            Text("Any agent that can start a local MCP server can use Schwips. Add a server with these settings:")
                .fixedSize(horizontal: false, vertical: true)
            Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 10, verticalSpacing: 8) {
                GridRow {
                    Text("Command").foregroundStyle(.secondary).gridColumnAlignment(.trailing)
                    AgentSetupLine(line: lines.helperPath)
                }
                GridRow {
                    Text("Arguments").foregroundStyle(.secondary)
                    Text("None")
                }
                GridRow {
                    Text("Key").foregroundStyle(.secondary)
                    Text("None")
                }
            }
            Text("The agent starts the command itself and talks to it over standard input and output. Schwips must be open, with “MCP Server enabled” turned on.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .font(.callout)
        .padding(20)
        .frame(width: 480)
    }
}

/// Fills `AgentsLine`: whether the server is on, how many agents are connected,
/// and how to open Settings and the setup guide.
struct AgentsLineModifier: ViewModifier {
    @Environment(AgentServer.self) private var server
    @Environment(\.openSettings) private var openSettings
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.environment(\.agentsLine, AgentsLine(
            isOn: server.isEnabled, connected: server.connectedCount,
            openSettings: { openSettings() },
            openSetup: { openWindow(id: SetupGuideScene.id) }
        ))
    }
}

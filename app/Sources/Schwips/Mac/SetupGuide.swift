import SwiftUI
import SchwipsCore

// Mac-only: the guide that connects an agent, in its own window so it can stay
// open next to Terminal or Claude.

/// One window: opening it again only brings it forward, at the step it is on.
/// It opens from Help, Settings and the empty cellar, and by itself only on a
/// fresh install (`SetupGuideAtLaunch`), never by restoration.
struct SetupGuideScene: Scene {
    static let id = "setup"
    let server: AgentServer

    var body: some Scene {
        Window("Set Up Your Agent", id: Self.id) {
            SetupGuideView()
                .environment(server)
        }
        .windowResizability(.contentSize)
        .restorationBehavior(.disabled)
        .defaultLaunchBehavior(.suppressed)
        // Not listed in the Window menu.
        .commandsRemoved()
    }
}

/// The guide's steps, in order.
private enum SetupStep: Int {
    case server, agent, connect, examples, cellarTracker

    var previous: SetupStep? { SetupStep(rawValue: rawValue - 1) }
    var next: SetupStep? { SetupStep(rawValue: rawValue + 1) }
}

private struct SetupGuideView: View {
    @State private var step = SetupStep.server
    @State private var agent = SetupAgent.claudeCode
    @Environment(\.dismissWindow) private var dismissWindow
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    heading
                        .font(.title2)
                        .fontWeight(.semibold)
                    content
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            // Each step starts at its top.
            .id(step)
            Divider()
            buttons
                .padding(16)
        }
        .frame(width: 560, height: 640)
        // A closed guide starts over.
        .onDisappear {
            step = .server
            agent = .claudeCode
        }
    }

    private var heading: Text {
        switch step {
        case .server: Text("Turn on the MCP server")
        case .agent: Text("Which agent do you use?")
        case .connect: Text(verbatim: SetupTexts(locale: locale).connectHeading(agent))
        case .examples: Text("What you can ask")
        case .cellarTracker: Text("Coming from CellarTracker?")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .server: SetupServerStep()
        case .agent: SetupAgentStep(agent: $agent)
        case .connect: SetupConnectStep(agent: agent)
        case .examples: SetupExamplesStep(agent: agent)
        case .cellarTracker: SetupCellarTrackerStep(agent: agent)
        }
    }

    private var buttons: some View {
        HStack {
            Spacer()
            Button("Back") { step = step.previous ?? step }
                .disabled(step.previous == nil)
            if let next = step.next {
                Button("Continue") { step = next }
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("Done") { dismissWindow(id: SetupGuideScene.id) }
                    .keyboardShortcut(.defaultAction)
            }
        }
    }
}

/// Help → Set Up Your Agent…, in place of the system's empty help entry.
struct SetupGuideCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .help) {
            Button("Set Up Your Agent…") { openWindow(id: SetupGuideScene.id) }
        }
    }
}

/// Opens the guide over the main window when the app decided at launch to do
/// so, and remembers that it did.
struct SetupGuideAtLaunch: ViewModifier {
    @Binding var isPending: Bool
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content.task {
            guard isPending else { return }
            isPending = false
            UserDefaults.standard.set(true, forKey: SetupGuideLaunch.shownKey)
            openWindow(id: SetupGuideScene.id)
        }
    }
}

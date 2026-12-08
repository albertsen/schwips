import AppKit
import SwiftUI
import SchwipsCore

// Mac-only: the controls that add Schwips to an agent, used by Settings → MCP
// Server and the setup guide.

/// Writes the desktop extension and opens it with Claude Desktop, which asks
/// the user to install it.
struct ClaudeDesktopButton: View {
    var helperPath: String
    @Environment(\.locale) private var locale
    @State private var claude = Self.findClaude()
    @State private var failed = false

    private static func findClaude() -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.anthropic.claudefordesktop")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button("Add to Claude Desktop…") { add() }
                .disabled(claude == nil)
            note
                .font(.caption)
                .fixedSize(horizontal: false, vertical: true)
        }
        // Claude Desktop may have been installed while the window was open.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            claude = Self.findClaude()
        }
    }

    @ViewBuilder
    private var note: some View {
        if claude == nil {
            Text("Claude Desktop isn’t installed.").foregroundStyle(.secondary)
        } else if failed {
            Text("Claude Desktop couldn’t be opened.").foregroundStyle(Theme.error)
        } else {
            Text("Claude Desktop then asks you to install it.").foregroundStyle(.secondary)
        }
    }

    private func add() {
        guard let claude else { return }
        failed = false
        do {
            let folder = FileManager.default.temporaryDirectory.appending(path: "ClaudeDesktop", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = folder.appending(path: DesktopExtension.fileName)
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
            let bundle = DesktopExtension(helperPath: helperPath, appVersion: version, icon: Self.icon(), locale: locale)
            try bundle.data.write(to: file, options: .atomic)
            NSWorkspace.shared.open([file], withApplicationAt: claude, configuration: NSWorkspace.OpenConfiguration()) { @Sendable _, error in
                if error != nil {
                    Task { @MainActor in failed = true }
                }
            }
        } catch {
            failed = true
        }
    }

    /// The app's icon as a PNG.
    private static func icon() -> Data? {
        let size = 256
        guard let image = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ), let context = NSGraphicsContext(bitmapImageRep: image) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = context
        NSApplication.shared.applicationIconImage.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
        return image.representation(using: .png, properties: [:])
    }
}

/// A line to paste, in a monospaced box with its copy icon. Settings keeps it to
/// one line; the guide wraps it, so all of it can be read.
struct AgentSetupLine: View {
    var line: String
    var wraps = false

    var body: some View {
        CopyBox(text: line) {
            Text(verbatim: line)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(wraps ? nil : 1)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: wraps)
                .help(Text(verbatim: line))
        }
    }
}

/// A sentence to say to an agent, with its copy icon.
struct CopyableSentence: View {
    var sentence: String

    var body: some View {
        CopyBox(text: sentence) {
            Text(verbatim: sentence)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A box around what can be copied, with the copy icon at its end.
private struct CopyBox<Content: View>: View {
    var text: String
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 8) {
            content.frame(maxWidth: .infinity, alignment: .leading)
            CopyButton(text: text)
        }
        .padding(.leading, 10)
        .padding(.trailing, 6)
        .padding(.vertical, 4)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
        .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color.secondary.opacity(0.3)) }
    }
}

/// The copy icon, which is a checkmark for a moment after a click.
private struct CopyButton: View {
    var text: String
    @State private var copied = false

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copied = true
        } label: {
            Label("Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                .labelStyle(.iconOnly)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .help("Copy")
        .task(id: copied) {
            guard copied else { return }
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}

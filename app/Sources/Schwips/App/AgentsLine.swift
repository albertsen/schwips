import SwiftUI

/// Whether the sidebar shows "MCP Server enabled (1)" and what a click on it
/// does, and how the empty cellar opens the setup guide. Only the Mac runs an
/// MCP server and fills this in; the default is off, so iOS never shows the
/// line.
struct AgentsLine {
    var isOn = false
    /// The number of agents connected, in brackets after the text.
    var connected = 0
    /// Opens Settings, which is the MCP Server tab.
    var openSettings: () -> Void = {}
    /// Opens the setup guide's window.
    var openSetup: () -> Void = {}
}

extension EnvironmentValues {
    @Entry var agentsLine = AgentsLine()
}

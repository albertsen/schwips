import Foundation

/// The link between `schwips-mcp` and the running app: JSON-RPC lines over TCP
/// on 127.0.0.1. The helper's first line is `hello` with the agent's name; the
/// app answers `{"state": "on"}` or `{"state": "off"}` and closes when off.
/// Anything else as the first line, such as an HTTP request a web page sends to
/// localhost, closes the connection. Turning the server off sends `off` to
/// every helper and closes.
public enum AgentLink {
    /// Fixed, so the helper finds the app without reading its container.
    /// 47823 is Buchhalter's.
    public static let defaultPort: UInt16 = 47824
    public static let portVariable = "SCHWIPS_MCP_PORT"

    public static let hello = "schwips/hello"
    public static let off = "schwips/off"

    /// The longest line the app accepts, which holds one call with its photos.
    public static let maxLineBytes = 256 * 1024 * 1024
    /// The longest first line: a hello holds only the agent's name.
    public static let maxHelloBytes = 64 * 1024

    /// `SCHWIPS_MCP_PORT` overrides the port for both sides, so a test run
    /// never reaches the user's running app.
    public static func port(environment: [String: String] = ProcessInfo.processInfo.environment) -> UInt16 {
        environment[portVariable].flatMap(UInt16.init) ?? defaultPort
    }

    /// The agent behind a connection's first line, or nil for anything but a hello.
    public static func readHello(_ line: Data) -> (id: JSONValue, client: AgentClientInfo)? {
        guard case .request(let id, hello, let params)? = try? JSONRPCMessage.decode(line) else { return nil }
        return (id, AgentClientInfo(json: params))
    }

    public static func helloResult(on: Bool) -> JSONValue {
        .fields([("state", .string(on ? "on" : "off"))])
    }
}

/// The helper inside the copy of Schwips that is running, and the lines
/// Settings → MCP Server offers to copy for it.
public struct AgentSetupLines: Sendable, Equatable {
    public var helperPath: String

    public init(helperPath: String) {
        self.helperPath = helperPath
    }

    /// The helper inside an app bundle.
    public init(bundleURL: URL) {
        helperPath = bundleURL.appending(path: "Contents/MacOS/schwips-mcp").path
    }

    /// For the Terminal. User scope, so every folder has it, not only the current one.
    public var claudeCode: String { "claude mcp add --scope user schwips -- \(shellQuoted)" }

    public var codex: String { "codex mcp add schwips -- \(shellQuoted)" }

    /// The path as one shell word: plain when it is safe, else in single quotes.
    private var shellQuoted: String {
        let safe = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/._-+")
        if !helperPath.isEmpty, helperPath.unicodeScalars.allSatisfy(safe.contains) { return helperPath }
        return "'" + helperPath.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
    }
}

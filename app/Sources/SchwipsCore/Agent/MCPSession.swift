import Foundation

/// The agent's name and version, from `initialize`.
public struct AgentClientInfo: Sendable, Equatable {
    public var name: String
    public var version: String

    public init(name: String, version: String) {
        self.name = name
        self.version = version
    }

    public var json: JSONValue {
        .fields([("name", .string(name)), ("version", .string(version))])
    }

    public init(json: JSONValue?) {
        name = json?["title"]?.string ?? json?["name"]?.string ?? "Agent"
        version = json?["version"]?.string ?? ""
    }
}

/// What the app answered when the helper said hello.
public enum AgentLinkState: Sendable, Equatable {
    /// The app is open and lets agents use the cellar.
    case on
    /// The app is open, but the checkbox in Settings → MCP Server is off.
    case off
    /// Nothing answered on the port: the app is closed.
    case notOpen
}

public enum AgentLinkError: Error, Equatable {
    /// The connection to the app ended before the answer came.
    case lost
    /// The call is longer than `AgentLink.maxLineBytes` and was not sent.
    case tooLarge
}

/// The helper's connection to the running app. `connect` says hello (with the
/// agent's name) when no connection is up, so every call can find an app that
/// was opened, or turned on, since the last one.
public protocol AgentBackend: Sendable {
    func connect(client: AgentClientInfo) async -> AgentLinkState
    func send(method: String, params: JSONValue?) async throws -> JSONValue
}

/// The MCP server as the agent sees it, run by `schwips-mcp` over stdio (MCP
/// 2025-11-25). It owns the session: `initialize`, `ping` and the
/// notifications. `tools/list` and `tools/call` go to the app, which works on
/// the cellar; while the app is closed or off, the session answers them itself,
/// so the agent always sees the tools and learns why they don't work.
public actor MCPSession {
    /// Newest first. A client asking for another version gets the newest.
    public static let supportedVersions = ["2025-11-25", "2025-06-18", "2025-03-26"]
    public static let serverName = "schwips"

    private let backend: any AgentBackend
    private let version: String
    private let messages: AgentMessages
    private let catalog: AgentToolCatalog
    private let readFile: @Sendable (String) throws -> Data
    private var client = AgentClientInfo(name: "Agent", version: "")
    /// The last `tools/list` came from the helper's own catalog, so the app's
    /// list (in the app's language) is announced once it can be reached.
    private var listedOffline = false

    public init(
        backend: any AgentBackend, version: String, locale: Locale = .current,
        readFile: @escaping @Sendable (String) throws -> Data = MCPSession.readPhoto
    ) {
        self.readFile = readFile
        self.backend = backend
        self.version = version
        messages = AgentMessages(locale: locale)
        catalog = AgentToolCatalog(locale: locale)
    }

    /// One line from the agent in, the lines to write back out. A line that is
    /// not JSON-RPC gets a parse error, as the protocol asks.
    public func handle(line: Data) async -> [JSONRPCMessage] {
        let message: JSONRPCMessage
        do {
            message = try JSONRPCMessage.decode(line)
        } catch {
            return [.error(id: nil, code: JSONRPCMessage.parseError, message: "Parse error")]
        }
        return await handle(message)
    }

    public func handle(_ message: JSONRPCMessage) async -> [JSONRPCMessage] {
        // Notifications (initialized, cancelled) and answers need no reply.
        guard case .request(let id, let method, let params) = message else { return [] }
        switch method {
        case "initialize":
            return [.response(id: id, result: initialize(params))]
        case "ping":
            return [.response(id: id, result: .object([:]))]
        case "tools/list":
            return await listTools(id: id)
        case "tools/call":
            return await callTool(id: id, params: params)
        default:
            // Includes 2026-07-28's `server/discover`: the error makes such a
            // client fall back to `initialize`.
            return [.error(id: id, code: JSONRPCMessage.methodNotFound, message: "Method not found: \(method)")]
        }
    }

    // MARK: Lifecycle

    private func initialize(_ params: JSONValue?) -> JSONValue {
        client = AgentClientInfo(json: params?["clientInfo"])
        let asked = params?["protocolVersion"]?.string ?? ""
        let chosen = Self.supportedVersions.contains(asked) ? asked : Self.supportedVersions[0]
        return .fields([
            ("protocolVersion", .string(chosen)),
            ("capabilities", .fields([("tools", .fields([("listChanged", .bool(true))]))])),
            ("serverInfo", .fields([
                ("name", .string(Self.serverName)), ("title", .string("Schwips")), ("version", .string(version)),
            ])),
            ("instructions", .string(messages.instructions)),
        ])
    }

    // MARK: Tools

    private func listTools(id: JSONValue) async -> [JSONRPCMessage] {
        if await backend.connect(client: client) == .on, let result = try? await backend.send(method: "tools/list", params: nil) {
            listedOffline = false
            return [.response(id: id, result: result)]
        }
        listedOffline = true
        return [.response(id: id, result: catalog.listResult)]
    }

    private func callTool(id: JSONValue, params: JSONValue?) async -> [JSONRPCMessage] {
        var out: [JSONRPCMessage] = []
        switch await backend.connect(client: client) {
        case .notOpen:
            return [.response(id: id, result: Self.errorResult(messages.notOpen))]
        case .off:
            return [.response(id: id, result: Self.errorResult(messages.off))]
        case .on:
            if listedOffline {
                listedOffline = false
                out.append(.notification(method: "notifications/tools/list_changed", params: nil))
            }
        }
        do {
            let result = try await backend.send(method: "tools/call", params: try inlinePhotos(params))
            return out + [.response(id: id, result: result)]
        } catch let failure as FileFailure {
            return out + [.response(id: id, result: Self.errorResult(messages.photoUnreadable(failure.path)))]
        } catch AgentLinkError.tooLarge {
            return out + [.response(id: id, result: Self.errorResult(messages.tooLarge))]
        } catch {
            // The app quit, or the checkbox was turned off, during the call.
            let message: String
            if await backend.connect(client: client) == .off {
                message = messages.off
            } else if catalog.changesCellar(params?["name"]?.string) {
                message = messages.lostDuringChange
            } else {
                message = messages.notOpen
            }
            return out + [.response(id: id, result: Self.errorResult(message))]
        }
    }

    // MARK: Photo files

    private struct FileFailure: Error {
        var path: String
    }

    /// The app is sandboxed and never opens a path, so the helper reads each
    /// photo of `import_wines` and `add_photos` and sends its name and bytes.
    private func inlinePhotos(_ params: JSONValue?) throws -> JSONValue? {
        guard let name = params?["name"]?.string, name == "import_wines" || name == "add_photos",
              var call = params?.object, var arguments = call["arguments"]?.object else { return params }
        var total = 0
        func inline(_ photos: JSONValue) throws -> JSONValue {
            // Anything that isn't a list of paths is left for the app to refuse.
            guard let items = photos.array else { return photos }
            return .array(try items.map { item in
                guard let path = item.string else { return item }
                let data: Data
                do {
                    data = try readFile(path)
                } catch AgentLinkError.tooLarge {
                    throw AgentLinkError.tooLarge
                } catch {
                    throw FileFailure(path: path)
                }
                // Base64 adds a third; stop reading once the line can't be sent.
                total += (data.count + 2) / 3 * 4
                guard total <= AgentLink.maxLineBytes else { throw AgentLinkError.tooLarge }
                return .fields([
                    ("name", .string(URL(fileURLWithPath: path).lastPathComponent)),
                    ("data", .string(data.base64EncodedString())),
                ])
            })
        }
        if let photos = arguments["photos"] { arguments["photos"] = try inline(photos) }
        if let bottles = arguments["bottles"]?.array {
            arguments["bottles"] = .array(try bottles.map { bottle in
                guard var fields = bottle.object, let photos = fields["photos"] else { return bottle }
                fields["photos"] = try inline(photos)
                return .object(fields)
            })
        }
        call["arguments"] = .object(arguments)
        return .object(call)
    }

    /// An image file given by its full path, which may start with "~".
    public static func readPhoto(_ path: String) throws -> Data {
        let expanded = (path as NSString).expandingTildeInPath
        guard expanded.hasPrefix("/") else { throw CocoaError(.fileReadInvalidFileName) }
        let url = URL(fileURLWithPath: expanded).resolvingSymlinksInPath()
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard values.isRegularFile == true else { throw CocoaError(.fileReadUnsupportedScheme) }
        guard (values.fileSize ?? 0) <= AgentLink.maxLineBytes else { throw AgentLinkError.tooLarge }
        return try Data(contentsOf: url)
    }

    /// A `tools/call` result that tells the agent what went wrong.
    public static func errorResult(_ message: String) -> JSONValue {
        .fields([
            ("content", .array([.fields([("type", .string("text")), ("text", .string(message))])])),
            ("isError", .bool(true)),
        ])
    }
}

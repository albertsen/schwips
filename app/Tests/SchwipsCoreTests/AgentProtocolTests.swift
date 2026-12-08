import Foundation
import Testing
@testable import SchwipsCore

struct JSONRPCTests {
    @Test func messagesRoundTripAsOneLine() throws {
        let request = JSONRPCMessage.request(id: .number(7), method: "tools/call", params: .fields([("name", .string("get_wine"))]))
        let line = request.line
        #expect(line.last == 0x0A)
        #expect(line.dropLast().contains(0x0A) == false)
        #expect(try JSONRPCMessage.decode(Data(line.dropLast())) == request)
        let error = JSONRPCMessage.error(id: .string("a"), code: -32601, message: "x\ny")
        #expect(try JSONRPCMessage.decode(Data(error.line.dropLast())) == error)
    }

    @Test func wholeNumbersHaveNoFraction() {
        #expect(JSONValue.number(2019).encodedString() == "2019")
        #expect(JSONValue.number(12.5).encodedString() == "12.5")
    }

    @Test func anHTTPRequestIsNotJSON() {
        #expect(throws: JSONRPCMessage.DecodingError.notJSON) {
            try JSONRPCMessage.decode("POST /mcp HTTP/1.1")
        }
        #expect(throws: JSONRPCMessage.DecodingError.notJSONRPC) {
            try JSONRPCMessage.decode(#"{"id":1,"method":"x"}"#)
        }
    }

    @Test func aNullIdIsANotification() throws {
        #expect(try JSONRPCMessage.decode(#"{"jsonrpc":"2.0","method":"notifications/initialized"}"#)
            == .notification(method: "notifications/initialized", params: nil))
    }
}

/// A backend whose state the test sets, recording what the session sent.
actor FakeBackend: AgentBackend {
    var state: AgentLinkState
    private var failure: (error: AgentLinkError, then: AgentLinkState)?
    private(set) var sent: [(method: String, params: JSONValue?)] = []
    private(set) var clients: [AgentClientInfo] = []

    init(_ state: AgentLinkState) {
        self.state = state
    }

    func set(_ state: AgentLinkState) {
        self.state = state
    }

    /// The next send throws, and the app is in `then` afterwards.
    func fail(_ error: AgentLinkError = .lost, then: AgentLinkState) {
        failure = (error, then)
    }

    func connect(client: AgentClientInfo) async -> AgentLinkState {
        clients.append(client)
        return state
    }

    func send(method: String, params: JSONValue?) async throws -> JSONValue {
        sent.append((method, params))
        if let failure {
            self.failure = nil
            state = failure.then
            throw failure.error
        }
        return method == "tools/list" ? .fields([("tools", .array([]))]) : .fields([("from", .string("app"))])
    }
}

struct MCPSessionTests {
    private func request(_ method: String, _ params: JSONValue? = nil, id: Double = 1) -> JSONRPCMessage {
        .request(id: .number(id), method: method, params: params)
    }

    private func call(_ session: MCPSession, _ tool: String = "list_wines", id: Double = 1) async -> [JSONRPCMessage] {
        await session.handle(request("tools/call", .fields([("name", .string(tool))]), id: id))
    }

    private func result(_ messages: [JSONRPCMessage]) -> JSONValue? {
        for message in messages { if case .response(_, let result) = message { return result } }
        return nil
    }

    private func text(_ messages: [JSONRPCMessage]) -> String? {
        result(messages)?["content"]?.array?.first?["text"]?.string
    }

    @Test func initializeAnswersTheClientsVersionOrTheNewest() async {
        let session = MCPSession(backend: FakeBackend(.on), version: "1.0")
        let known = await session.handle(request("initialize", .fields([
            ("protocolVersion", .string("2025-06-18")),
        ])))
        #expect(result(known)?["protocolVersion"]?.string == "2025-06-18")
        #expect(result(known)?["capabilities"]?["tools"]?["listChanged"]?.bool == true)
        #expect(result(known)?["serverInfo"]?["name"]?.string == "schwips")
        #expect(result(known)?["instructions"]?.string == AgentMessages().instructions)
        let unknown = await session.handle(request("initialize", .fields([("protocolVersion", .string("2099-01-01"))])))
        #expect(result(unknown)?["protocolVersion"]?.string == "2025-11-25")
    }

    @Test func theAgentsNameGoesToTheApp() async {
        let backend = FakeBackend(.on)
        let session = MCPSession(backend: backend, version: "1.0")
        _ = await session.handle(request("initialize", .fields([
            ("clientInfo", .fields([("name", .string("claude-code")), ("title", .string("Claude Code")), ("version", .string("2.1"))])),
        ])))
        _ = await session.handle(request("tools/list"))
        #expect(await backend.clients.last?.name == "Claude Code")
    }

    @Test func anUnknownMethodIsAnError() async {
        let session = MCPSession(backend: FakeBackend(.on), version: "1.0")
        let out = await session.handle(request("server/discover"))
        guard case .error(_, let code, _) = out.first else { Issue.record("no error"); return }
        #expect(code == JSONRPCMessage.methodNotFound)
    }

    @Test func notificationsGetNoAnswerAndPingAnswers() async {
        let session = MCPSession(backend: FakeBackend(.on), version: "1.0")
        #expect(await session.handle(.notification(method: "notifications/initialized", params: nil)).isEmpty)
        #expect(result(await session.handle(request("ping"))) == .object([:]))
    }

    @Test func closedAppListsTheCatalogAndExplainsOnCall() async {
        let session = MCPSession(backend: FakeBackend(.notOpen), version: "1.0")
        let list = await session.handle(request("tools/list"))
        #expect(result(list)?["tools"]?.array?.count == AgentToolCatalog().tools.count)
        let answer = await call(session)
        #expect(result(answer)?["isError"]?.bool == true)
        #expect(text(answer) == AgentMessages().notOpen)
    }

    @Test func offAppExplainsTheCheckbox() async {
        let session = MCPSession(backend: FakeBackend(.off), version: "1.0")
        #expect(text(await call(session)) == AgentMessages().off)
    }

    @Test func anOpenAppAnswersAndTheListChangesOnceAfterAnOfflineList() async {
        let backend = FakeBackend(.notOpen)
        let session = MCPSession(backend: backend, version: "1.0")
        _ = await session.handle(request("tools/list"))
        await backend.set(.on)
        let first = await call(session, id: 2)
        #expect(first.first == .notification(method: "notifications/tools/list_changed", params: nil))
        #expect(result(first)?["from"]?.string == "app")
        #expect(await call(session, id: 3).count == 1)
    }

    @Test func aCallLostToTurningOffSaysSo() async {
        let backend = FakeBackend(.on)
        await backend.fail(then: .off)
        let session = MCPSession(backend: backend, version: "1.0")
        #expect(text(await call(session)) == AgentMessages().off)
    }

    @Test func aChangeLostToQuittingAsksToCheck() async {
        let backend = FakeBackend(.on)
        await backend.fail(then: .notOpen)
        let session = MCPSession(backend: backend, version: "1.0")
        #expect(text(await call(session, "add_bottle")) == AgentMessages().lostDuringChange)
    }

    @Test func aCallTooLargeToSendSaysSo() async {
        let backend = FakeBackend(.on)
        await backend.fail(.tooLarge, then: .on)
        let session = MCPSession(backend: backend, version: "1.0")
        #expect(text(await call(session, "import_wines")) == AgentMessages().tooLarge)
    }
}

struct LineBufferTests {
    @Test func linesAreSplitAcrossChunks() throws {
        var buffer = LineBuffer()
        #expect(try buffer.append(Data("{\"a\":1}\n{\"b\"".utf8)) == [Data("{\"a\":1}".utf8)])
        #expect(try buffer.append(Data(":2".utf8)) == [])
        #expect(try buffer.append(Data("}\r\n\nrest\n".utf8)) == [Data("{\"b\":2}".utf8), Data("rest".utf8)])
    }

    @Test func aLineUpToTheLimitPasses() throws {
        var buffer = LineBuffer(limit: 4)
        #expect(try buffer.append(Data("abcd\nefgh\n".utf8)) == [Data("abcd".utf8), Data("efgh".utf8)])
    }

    @Test func aLineOverTheLimitFails() {
        var unfinished = LineBuffer(limit: 4)
        #expect(throws: LineBuffer.Overflow.self) {
            _ = try unfinished.append(Data("abc".utf8))
            _ = try unfinished.append(Data("de".utf8))
        }
        var finished = LineBuffer(limit: 4)
        #expect(throws: LineBuffer.Overflow.self) { try finished.append(Data("abcde\n".utf8)) }
    }

    @Test func theLimitsOfTheLink() {
        #expect(AgentLink.maxLineBytes == 256 * 1024 * 1024)
        #expect(AgentLink.maxHelloBytes < AgentLink.maxLineBytes)
    }
}

struct AgentLinkTests {
    @Test func onlyAHelloOpensAConnection() throws {
        let client = AgentClientInfo(name: "Claude Code", version: "2.1")
        let line = JSONRPCMessage.request(id: .number(1), method: AgentLink.hello, params: client.json).line
        let hello = try #require(AgentLink.readHello(Data(line.dropLast())))
        #expect(hello.id == .number(1) && hello.client == client)

        for other in [
            "GET / HTTP/1.1",
            "POST /mcp HTTP/1.1",
            #"{"jsonrpc":"2.0","id":1,"method":"tools/list"}"#,
            #"{"jsonrpc":"2.0","method":"schwips/hello"}"#,
            #"{"id":1,"method":"schwips/hello"}"#,
        ] {
            #expect(AgentLink.readHello(Data(other.utf8)) == nil, "\(other)")
        }
    }

    @Test func thePortCanBeMoved() {
        #expect(AgentLink.port(environment: [:]) == 47824)
        #expect(AgentLink.port(environment: ["SCHWIPS_MCP_PORT": "50000"]) == 50000)
        #expect(AgentLink.port(environment: ["SCHWIPS_MCP_PORT": "x"]) == 47824)
    }
}

struct AgentSettingsTests {
    @Test func linesNameTheRunningCopy() {
        let lines = AgentSetupLines(bundleURL: URL(fileURLWithPath: "/Applications/Schwips.app"))
        let helper = "/Applications/Schwips.app/Contents/MacOS/schwips-mcp"
        #expect(lines.helperPath == helper)
        #expect(lines.claudeCode == "claude mcp add --scope user schwips -- \(helper)")
        #expect(lines.codex == "codex mcp add schwips -- \(helper)")
    }

    @Test func aPathWithSpacesIsOneShellWord() {
        let helper = "/Users/a/My Apps/Anna's/Schwips.app/Contents/MacOS/schwips-mcp"
        let lines = AgentSetupLines(helperPath: helper)
        let quoted = #"'/Users/a/My Apps/Anna'\''s/Schwips.app/Contents/MacOS/schwips-mcp'"#
        #expect(lines.claudeCode.hasSuffix("-- \(quoted)"))
        #expect(lines.codex.hasSuffix("-- \(quoted)"))
    }

    @Test func theLastChangeNamesTheWine() {
        let messages = AgentMessages(locale: Locale(identifier: "en_US"))
        let line = messages.lastChange(AgentChange(action: "Add Bottle", subject: "Diel Eierfels"), at: .now)
        #expect(line.hasSuffix("· Add Bottle: “Diel Eierfels”"))
    }
}

struct DesktopExtensionTests {
    private let helper = "/Users/a/My Apps/Anna's/Schwips.app/Contents/MacOS/schwips-mcp"

    /// What `unzip` prints, and whether it succeeded.
    private func unzip(_ arguments: [String]) throws -> (ok: Bool, output: Data) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus == 0, output)
    }

    private func write(_ data: Data) throws -> URL {
        let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).mcpb")
        try data.write(to: file)
        return file
    }

    @Test func theArchiveUnpacksToTheManifestAndTheIcon() throws {
        let icon = Data((0..<5000).map { UInt8($0 % 251) })
        let file = try write(DesktopExtension(helperPath: helper, appVersion: "0.1", icon: icon).data)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(try unzip(["-tqq", file.path]).ok)
        #expect(try unzip(["-p", file.path, "icon.png"]).output == icon)
        let manifest = try JSONDecoder().decode(JSONValue.self, from: unzip(["-p", file.path, "manifest.json"]).output)
        #expect(manifest["manifest_version"]?.string == "0.3")
        #expect(manifest["name"]?.string == "schwips")
        #expect(manifest["version"]?.string == "0.1.0")
        #expect(manifest["author"]?["name"]?.string == "Schwips")
        #expect(manifest["icon"]?.string == "icon.png")
        #expect(manifest["server"]?["type"]?.string == "binary")
        #expect(manifest["server"]?["mcp_config"]?["command"]?.string == helper)
    }

    @Test func withoutAnIconTheManifestNamesNone() throws {
        let bundle = DesktopExtension(helperPath: helper, appVersion: "2.3.4")
        #expect(bundle.manifest["icon"] == nil)
        #expect(bundle.manifest["version"]?.string == "2.3.4")
    }

    @Test func theChecksumIsZips() {
        #expect(ZipArchive.checksum(Data("123456789".utf8)) == 0xCBF4_3926)
    }
}

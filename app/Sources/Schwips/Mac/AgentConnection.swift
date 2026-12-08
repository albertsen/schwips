import Foundation
import Network
import SchwipsCore

/// One `schwips-mcp` connected to the app. It runs on the main queue, so its
/// calls reach the main context directly; the helper's calls are handled one at
/// a time, in the order they arrive.
final class AgentConnection {
    private let connection: NWConnection
    private weak var server: AgentServer?
    private let makeTools: (_ mayWrite: @escaping @MainActor () -> Bool) -> AgentTools
    /// Set by a valid hello; nil until then.
    private var tools: AgentTools?
    /// The agent's name and version, from the hello.
    private(set) var client: AgentClientInfo?
    private var buffer = LineBuffer(limit: AgentLink.maxHelloBytes)
    private var inbox: [Data] = []
    private var isWorking = false
    private var isClosing = false
    private var isClosed = false

    /// A helper that said hello while the server was on.
    var isAgent: Bool { tools != nil && !isClosing && !isClosed }

    init(connection: NWConnection, server: AgentServer, makeTools: @escaping (@escaping @MainActor () -> Bool) -> AgentTools) {
        self.connection = connection
        self.server = server
        self.makeTools = makeTools
    }

    func start() {
        connection.stateUpdateHandler = { [weak self] state in
            MainActor.assumeIsolated {
                switch state {
                case .failed, .cancelled: self?.close()
                default: break
                }
            }
        }
        connection.start(queue: .main)
        receive()
    }

    /// The checkbox was cleared: the helper is told and the connection ends. A
    /// call in progress gets no answer, and saves nothing.
    func shutDown() {
        guard tools != nil else {
            close()
            return
        }
        isClosing = true
        inbox.removeAll()
        write(.notification(method: AgentLink.off, params: nil))
        closeAfterSending()
        server?.connected(self)
    }

    // MARK: Receiving

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1 << 22) { [weak self] data, _, isComplete, error in
            MainActor.assumeIsolated {
                guard let self, !self.isClosed else { return }
                do {
                    for line in try self.buffer.append(data ?? Data()) { self.arrived(line) }
                } catch {
                    self.close()
                    return
                }
                if isComplete || error != nil {
                    self.close()
                } else if !self.isClosed {
                    self.receive()
                }
            }
        }
    }

    private func arrived(_ line: Data) {
        guard !isClosing, !isClosed else { return }
        guard tools != nil else {
            hello(line)
            return
        }
        inbox.append(line)
        workOff()
    }

    /// The first line must be the helper's hello; anything else (an HTTP request
    /// from a web page) closes the connection without an answer.
    private func hello(_ line: Data) {
        guard let hello = AgentLink.readHello(line) else {
            close()
            return
        }
        let on = server?.isEnabled == true
        write(.response(id: hello.id, result: AgentLink.helloResult(on: on)))
        guard on else {
            isClosing = true
            closeAfterSending()
            return
        }
        buffer.limit = AgentLink.maxLineBytes
        client = hello.client
        // Once this connection ends, or the checkbox is cleared, its calls save nothing.
        tools = makeTools { [weak self] in self?.isAgent == true }
        server?.connected(self)
    }

    // MARK: Calls

    private func workOff() {
        guard !isWorking, !isClosing, !inbox.isEmpty else { return }
        isWorking = true
        let line = inbox.removeFirst()
        Task {
            if let answer = await answer(line), !isClosing { write(answer) }
            isWorking = false
            workOff()
        }
    }

    private func answer(_ line: Data) async -> JSONRPCMessage? {
        guard case .request(let id, let method, let params)? = try? JSONRPCMessage.decode(line) else { return nil }
        switch method {
        case "tools/list":
            return .response(id: id, result: AgentToolCatalog().listResult)
        case "tools/call":
            guard let tools else { return nil }
            let result = await tools.call(params)
            if let change = result.change { server?.record(change) }
            return .response(id: id, result: result.json)
        default:
            return .error(id: id, code: JSONRPCMessage.methodNotFound, message: "Method not found: \(method)")
        }
    }

    // MARK: Writing and closing

    private func write(_ message: JSONRPCMessage) {
        guard !isClosed else { return }
        connection.send(content: message.line, completion: .contentProcessed { _ in })
    }

    private func closeAfterSending() {
        guard !isClosed else { return }
        connection.send(content: nil, contentContext: .finalMessage, isComplete: true, completion: .contentProcessed { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        })
    }

    private func close() {
        guard !isClosed else { return }
        isClosed = true
        connection.cancel()
        server?.closed(self)
    }
}

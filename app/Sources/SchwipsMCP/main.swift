import Foundation
import SchwipsCore

// `schwips-mcp`: the MCP server an agent starts (Claude Code, Claude Desktop,
// Codex). It lives in Schwips.app/Contents/MacOS, so `Bundle.main` is the app
// and its texts come from the app's catalog. It speaks MCP on stdin and stdout
// and hands the tools to the running app; stdout carries nothing but protocol
// lines.

let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
let session = MCPSession(backend: AppLink(port: AgentLink.port()), version: version)

// Not `bytes.lines`, which also splits at U+2028, a character JSON may hold.
var buffer = LineBuffer(limit: AgentLink.maxLineBytes)
while true {
    let chunk = FileHandle.standardInput.availableData
    if chunk.isEmpty { break }
    let lines: [Data]
    do {
        lines = try buffer.append(chunk)
    } catch {
        FileHandle.standardError.write(Data("schwips-mcp: a message is too long\n".utf8))
        exit(1)
    }
    for line in lines {
        for message in await session.handle(line: line) {
            FileHandle.standardOutput.write(message.line)
        }
    }
}

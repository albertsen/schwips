import Foundation
import Testing
@testable import SchwipsCore

struct ImportRequestTests {
    /// Real researched bottles as an agent passes them: photos as paths, which
    /// the helper turns into names and bytes.
    @Test func aRealCallPassesTheHelperAndDecodes() async throws {
        let arguments = try JSONValue.decode(Data(contentsOf: fixtureURL("import.json")))
        let backend = FakeBackend(.on)
        let session = MCPSession(backend: backend, version: "1.0", readFile: { _ in Data("photo".utf8) })
        _ = await session.handle(.request(id: .number(1), method: "tools/call", params: .fields([
            ("name", .string("import_wines")), ("arguments", arguments),
        ])))
        let sent = try #require(await backend.sent.last?.params?["arguments"])
        let request = try ImportRequest.decode(sent)
        #expect(!request.bottles.isEmpty)
        #expect(request.bottles.allSatisfy { $0.wine?.producer.isEmpty == false })
        let photo = try #require(request.bottles.first?.photos?.first)
        #expect(!photo.name.contains("/") && photo.data == Data("photo".utf8))
    }

    private func message(_ bottle: String) -> String? {
        do {
            let json = #"{"bottles":[\#(Self.valid),\#(bottle)]}"#
            _ = try ImportRequest.decode(JSONValue.decode(Data(json.utf8)))
            return nil
        } catch {
            return (error as? ImportError)?.message
        }
    }

    static let valid = #"""
    {"wine":{"producer":"Diel","name":"Eierfels","vintage":2023,"wine_type":"wine","color":"white",
             "sweetness":"dry","import_confidence":0.9,"grapes":[{"canonical":"Riesling","color":"white"}]},
     "bottle":{"bottle_size_ml":750,"current_value":26.0,"status":"in_stock"}}
    """#

    private func changed(_ old: String, _ new: String) -> String? {
        message(Self.valid.replacingOccurrences(of: old, with: new))
    }

    @Test func validBottlesHaveNoError() {
        #expect(message(Self.valid) == nil)
        #expect(message(#"{"wine_number":3,"bottle":{}}"#) == nil)
    }

    @Test func theFirstProblemNamesBottleAndField() {
        #expect(changed(#""vintage":2023"#, #""vintage":"20x3""#) == "Bottle 2: “vintage” must be a whole number.")
        #expect(changed(#""producer":"Diel","#, "") == "Bottle 2: “producer” is missing.")
        #expect(changed(#""producer":"Diel""#, #""producer":" ""#) == "Bottle 2: “producer” must not be empty.")
        #expect(changed(#""color":"white","#, #""color":"blue","#) == "Bottle 2: “color” has a value that isn’t allowed.")
        #expect(changed(#""import_confidence":0.9"#, #""import_confidence":1.5"#) == "Bottle 2: “import_confidence” must be between 0 and 1.")
        #expect(changed(#""status":"in_stock""#, #""consumed_date":"2026-02-30""#) == "Bottle 2: “consumed_date” has a value that isn’t allowed.")
        #expect(message(#"{"bottle":{}}"#) == "Bottle 2: “wine” is missing.")
    }

    @Test func noBottlesIsAnError() {
        #expect(throws: ImportError("“bottles” must not be empty.")) {
            try ImportRequest.decode(.fields([("bottles", .array([]))]))
        }
    }
}

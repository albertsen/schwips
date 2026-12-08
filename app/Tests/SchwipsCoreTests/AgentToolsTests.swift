import Foundation
import SwiftData
import Testing
@testable import SchwipsCore

/// A cellar with the tools an agent gets, on one context with the window's undo
/// manager, which no tool may use.
@MainActor
private struct Fixture {
    let cellar: Cellar
    var tools: AgentTools { AgentTools(context: cellar.context) }

    init() throws {
        cellar = try makeCellar(undo: true)
    }

    func call(_ name: String, _ arguments: String = "{}", with tools: AgentTools? = nil) async throws -> AgentToolResult {
        let params = JSONValue.fields([("name", .string(name)), ("arguments", try JSONValue.decode(Data(arguments.utf8)))])
        return await (tools ?? self.tools).call(params)
    }

    /// The JSON of a successful call.
    func answer(_ name: String, _ arguments: String = "{}") async throws -> JSONValue {
        let result = try await call(name, arguments)
        try #require(result.json["isError"] == nil, "\(Self.text(result) ?? "")")
        return try JSONValue.decode(Data(try #require(Self.text(result)).utf8))
    }

    /// The message of a failed call.
    func failure(_ name: String, _ arguments: String = "{}") async throws -> String? {
        let result = try await call(name, arguments)
        #expect(result.json["isError"]?.bool == true, "\(name) \(arguments)")
        #expect(result.change == nil)
        return Self.text(result)
    }

    static func text(_ result: AgentToolResult) -> String? {
        result.json["content"]?.array?.first?["text"]?.string
    }

    /// Diel 1 (two in stock), Diel 2, a drunk red 3 and a sparkling 4.
    func sample() throws {
        try addWine(cellar, number: 1, producer: "Diel", name: "Eierfels", vintage: 2023, price: 26, rating: 4, drink: 2026...2033,
                    grapes: [("Riesling", nil)], inStock: 2, created: Date(timeIntervalSince1970: 100))
        try addWine(cellar, number: 2, producer: "Diel", name: "Goldloch GG", vintage: 2023, price: 44, drink: 2027...2041,
                    grapes: [("Riesling", nil)], created: Date(timeIntervalSince1970: 300))
        try addWine(cellar, number: 3, producer: "Château Sérilhan", vintage: 2019, color: .red, price: 19,
                    grapes: [("Merlot", nil)], inStock: 0, drunk: 1, created: Date(timeIntervalSince1970: 200))
        try addWine(cellar, number: 4, producer: "Ägidius", color: .white, type: .sparkling,
                    grapes: [("Grauburgunder", "Pinot Grigio")], drunk: 1)
    }

    func photos(on number: Int, _ names: [String]) throws {
        let image = try PhotoShrinker.shrinkNow(makeJPEG(width: 2400, height: 1800))
        try cellar.addPhotos(names.map { ($0, image) }, to: try wine(number))
    }

    func wine(_ number: Int) throws -> Wine {
        try #require(try cellar.wine(number: number))
    }
}

private func numbers(_ answer: JSONValue) -> [Int] {
    (answer["wines"]?.array ?? []).compactMap { $0["number"]?.int }
}

@MainActor
struct AgentReadingTests {
    @Test func listsMatchTheWindowsQuery() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        let wines = try fixture.cellar.wines()
        let year = Day.currentYear()
        func window(_ query: CellarQuery) -> [Int] { query.results(wines).map(\.number) }

        for (id, list) in AgentToolCatalog.lists {
            #expect(numbers(try await fixture.answer("list_wines", #"{"list":"\#(id)"}"#)) == window(CellarQuery(list: list, year: year)))
        }
        for (id, field) in AgentToolCatalog.sortFields {
            for ascending in [true, false] {
                let answer = try await fixture.answer("list_wines", #"{"list":"all","sort":"\#(id)","ascending":\#(ascending)}"#)
                let sort = CellarSort(field: field, ascending: ascending)
                #expect(numbers(answer) == window(CellarQuery(list: .all, sort: sort, year: year)), "\(id) \(ascending)")
            }
        }
        #expect(numbers(try await fixture.answer("list_wines")) == window(CellarQuery(list: .inStock, year: year)))
        #expect(numbers(try await fixture.answer("list_wines", #"{"list":"all","search":"serilhan"}"#)) == [3])
    }

    @Test func theEightFilters() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        try fixture.cellar.edit(.country, to: "Österreich", on: try fixture.wine(4))
        try fixture.cellar.edit(.region, to: "Wachau", on: try fixture.wine(4))
        func found(_ filter: String) async throws -> [Int] {
            numbers(try await fixture.answer("list_wines", #"{"list":"all",\#(filter)}"#))
        }
        #expect(try await found(#""color":"red""#) == [3])
        #expect(try await found(#""wine_type":"sparkling""#) == [4])
        #expect(try await found(#""grape":"Merlot""#) == [3])
        #expect(try await found(#""country":"osterreich""#) == [4])
        #expect(try await found(#""region":"Wachau""#) == [4])
        #expect(try await found(#""producer":"diel""#) == [1, 2])
        #expect(try await found(#""price":40"#) == [2])
        #expect(try await found(#""price":25"#) == [1])
        #expect(try await found(#""rating":4"#) == [1])
        #expect(try await fixture.failure("list_wines", #"{"color":"Rot"}"#) == "“color” has a value that isn’t allowed.")
        #expect(try await fixture.failure("list_wines", #"{"colour":"red"}"#) == "There is no argument “colour”.")
    }

    @Test func aWineComesInFullWithNamesAndLink() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        try fixture.photos(on: 3, ["front.jpeg"])
        let wine = try await fixture.answer("get_wine", #"{"number":3}"#)
        #expect(wine["link"]?.string == "schwips://wine/3")
        #expect(wine["color"]?.string == "Red")
        #expect(wine["bottles_in_stock"]?.int == 0)
        #expect(wine["bottles"]?.array?.first?["status"]?.string == "Drunk")
        #expect(wine["bottles"]?.array?.first?["consumed_date"]?.string == "2026-10-01")
        #expect(wine["photos"]?.array?.first?["main"]?.bool == true)
        #expect(wine["grapes"]?.array?.first?["canonical"]?.string == "Merlot")
        let listed = try await fixture.answer("list_wines", #"{"list":"all"}"#)
        #expect(listed["wines"]?.array?.allSatisfy { $0["link"]?.string?.hasPrefix("schwips://wine/") == true } == true)
        #expect(try await fixture.failure("get_wine", #"{"number":999}"#) == "Wine 999 isn’t in your cellar.")
        #expect(try await fixture.failure("get_wine") == "“number” is missing.")
    }

    @Test func aPhotoComesAsASmallerImage() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        try fixture.photos(on: 1, ["front.jpeg"])
        let result = try await fixture.call("get_photo", #"{"number":1}"#)
        let image = try #require(result.json["content"]?.array?.first)
        #expect(image["type"]?.string == "image" && image["mimeType"]?.string == "image/jpeg")
        let data = try #require(Data(base64Encoded: image["data"]?.string ?? ""))
        #expect(pixelSize(of: data) == (1600, 1200))
        #expect(result.change == nil)
        #expect(try await fixture.failure("get_photo", #"{"number":2}"#) == "Wine 2 has no photos.")
        #expect(try await fixture.failure("get_photo", #"{"number":1,"photo":"x"}"#) == "Wine 1 has no photo with that id.")
    }

    @Test func grapesWithTheirSynonyms() async throws {
        let fixture = try Fixture()
        try fixture.cellar.seedGrapesIfEmpty()
        let grapes = try await fixture.answer("list_grapes")["grapes"]?.array ?? []
        let grauburgunder = try #require(grapes.first { $0["name"]?.string == "Grauburgunder" })
        #expect(grauburgunder["synonyms"]?.array?.compactMap(\.string).contains("Pinot Grigio") == true)
        #expect(grauburgunder["wines"]?.int == 0)
    }
}

@MainActor
struct AgentEditingTests {
    @Test func aBadValueSavesNothing() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        let year = String(Day.currentYear())
        let message = try await fixture.failure("update_wine", #"{"number":1,"source":"user","region":"Nahe","vintage":1850}"#)
        #expect(message == "Enter a year between 1900 and \(year), or leave it empty for a wine without vintage.")
        let wine = try fixture.wine(1)
        #expect(wine.region == nil && wine.vintage == 2023 && !fixture.cellar.context.hasChanges)
        #expect(try await fixture.failure("update_wine", #"{"number":1,"source":"user","color":"blue"}"#)
            == "“color” has a value that isn’t allowed.")
        #expect(try await fixture.failure("update_wine", #"{"number":1,"rating":6}"#) == "“rating” must be between 1 and 5.")
        #expect(try await fixture.failure("update_wine", #"{"number":1,"source":"user","producer":null}"#)
            == "The winery can’t be empty.")
        #expect(try await fixture.failure("update_wine", #"{"number":1,"region":"Nahe"}"#) == "“source” is missing.")
        #expect(wine.region == nil && wine.rating == 4)
    }

    @Test func factsKeepTheirSourceAndIdentityTheMatchKey() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        let wine = try fixture.wine(1)
        let signature = wine.signature
        let result = try await fixture.call("update_wine", """
        {"number":1,"source":"research","drink_until":2040,"name":"Eierfels GG","abv":12.5,"current_value":31,
         "residual_sugar_gl":4.5,"acidity_gl":7,"is_organic":true,"is_vegan":false,"external_links":["https://example.com"]}
        """)
        #expect(result.change == AgentChange(action: "Edit Wine", subject: "Diel Eierfels GG 2023"))
        #expect(wine.drinkFrom == 2026 && wine.drinkUntil == 2040)
        #expect(wine.abv == 12.5 && wine.residualSugar == 4.5 && wine.acidity == 7)
        #expect(wine.isOrganic == true && wine.isVegan == false && wine.externalLinks == ["https://example.com"])
        #expect(wine.allBottles.allSatisfy { $0.price == 31 })
        for key in ["drink_from", "drink_until", "name", "abv", "current_value", "residual_sugar_gl", "is_organic", "external_links"] {
            #expect(wine.dataSources[key] == .research, "\(key)")
        }
        #expect(wine.signature != signature && wine.signature == Signature.compute(wine.signatureInput))
        let answer = try await fixture.answer("get_wine", #"{"number":1}"#)
        #expect(answer["sources"]?["drink_from"]?.string == "Research")
    }

    @Test func ratingAndNotesNeedNoSourceAndNullRemoves() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        let wine = try fixture.wine(1)
        _ = try await fixture.answer("update_wine", #"{"number":1,"rating":5,"user_notes":"Zu jung"}"#)
        #expect(wine.rating == 5 && wine.userNotes == "Zu jung" && wine.dataSources["user_notes"] == .user)
        _ = try await fixture.answer("update_wine", #"{"number":1,"rating":null,"user_notes":null}"#)
        #expect(wine.rating == nil && wine.userNotes == nil)
        _ = try await fixture.answer("update_wine", #"{"number":1,"source":"user","drink_from":null,"drink_until":null}"#)
        #expect(wine.drinkFrom == nil && wine.drinkUntil == nil)
        // Nothing new: no change to record, and no source needed.
        #expect(try await fixture.call("update_wine", #"{"number":1,"producer":"Diel","current_value":26}"#).change == nil)
    }

    @Test func grapesAreReplacedAndASynonymLearned() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        let wine = try fixture.wine(1)
        let grapes = #"{"number":1,"source":"label","grapes":[{"canonical":"Grauburgunder","label_name":"Ruländer","percentage":60},{"canonical":"Auxerrois","color":"white"}]}"#
        _ = try await fixture.answer("update_wine", grapes)
        #expect(wine.grapeDisplayNames == ["Ruländer", "Auxerrois"])
        #expect(wine.canonicalGrapeNames == ["Grauburgunder", "Auxerrois"])
        #expect(wine.orderedGrapes.first?.percentage == 60)
        #expect(wine.dataSources["grapes"] == .label)
        #expect(wine.signature == Signature.compute(wine.signatureInput))
        #expect(try fixture.cellar.grapes().filter { $0.name == "Grauburgunder" }.count == 1)
        #expect(try fixture.cellar.context.fetch(FetchDescriptor<GrapeAlias>()).contains { $0.alias == "Ruländer" })
        #expect(try fixture.cellar.context.fetchCount(FetchDescriptor<WineGrape>()) == 5)
        // The same grapes again, by synonym, change nothing.
        #expect(try await fixture.call("update_wine", grapes).change == nil)
        _ = try await fixture.answer("update_wine", #"{"number":1,"source":"user","grapes":[]}"#)
        #expect(wine.orderedGrapes.isEmpty)
    }

    @Test func bottlesFollowTheWindowsRules() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        let wine = try fixture.wine(1)
        let first = try #require(wine.inStockBottles.first)
        let yesterday = Day.iso(Date.now.addingTimeInterval(-86_400))
        let tomorrow = Day.iso(Date.now.addingTimeInterval(86_400))

        #expect(try await fixture.failure("mark_drunk", #"{"number":1,"date":"\#(tomorrow)"}"#) == "The date can’t be in the future.")
        let drunk = try await fixture.call("mark_drunk", #"{"number":1,"date":"\#(yesterday)"}"#)
        #expect(drunk.change?.action == "Mark as Drunk")
        #expect(first.status == .consumed && first.drunkOn.map { Day.iso($0) } == yesterday)

        let id = first.id.uuidString
        #expect(try await fixture.failure("remove_bottle", #"{"number":1,"bottle":"\#(id)"}"#) == "Only a bottle in stock can be removed.")
        #expect(try await fixture.failure("mark_drunk", #"{"number":1,"bottle":"\#(id)"}"#) == "Only a bottle in stock can be marked as drunk.")
        #expect(try await fixture.failure("set_drunk_date", #"{"number":1,"bottle":"\#(id)","date":"\#(tomorrow)"}"#) == "The date can’t be in the future.")
        #expect(try await fixture.failure("set_drunk_date", #"{"number":1,"bottle":"\#(id)","date":"1.2.2026"}"#) == "“date” has a value that isn’t allowed.")
        _ = try await fixture.answer("set_drunk_date", #"{"number":1,"bottle":"\#(id)","date":"2026-01-02"}"#)
        #expect(first.drunkOn.map { Day.iso($0) } == "2026-01-02")
        _ = try await fixture.answer("set_bottle_location", #"{"number":1,"bottle":"\#(id)","location":"Regal 2"}"#)
        #expect(first.location == "Regal 2")
        _ = try await fixture.answer("set_bottle_location", #"{"number":1,"bottle":"\#(id)","location":null}"#)
        #expect(first.location == nil)

        _ = try await fixture.answer("add_bottle", #"{"number":1}"#)
        #expect(wine.inStockCount == 2)
        let added = try #require(wine.inStockBottles.last)
        #expect(added.price == 26)
        #expect(try await fixture.failure("set_drunk_date", #"{"number":1,"bottle":"\#(added.id)","date":"2026-01-02"}"#) == "Only a drunk bottle has a drunk date.")
        _ = try await fixture.answer("remove_bottle", #"{"number":1,"bottle":"\#(added.id)"}"#)
        #expect(wine.inStockCount == 1)
        #expect(try await fixture.failure("remove_bottle", #"{"number":2,"bottle":"\#(added.id)"}"#) == "Wine 2 has no bottle with that id.")
        #expect(try await fixture.failure("mark_drunk", #"{"number":3}"#) == "Wine 3 has no bottle in stock.")
    }

    @Test func deletingTakesEverythingAndKeepsTheNumber() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        try fixture.photos(on: 4, ["a.jpeg"])
        // The user's own steps on that wine, which must not bring it back.
        try fixture.cellar.edit(.region, to: "Wachau", on: try fixture.wine(4))
        try fixture.cellar.addBottle(to: try fixture.wine(4))
        fixture.cellar.undoManager?.undo()

        let result = try await fixture.call("delete_wine", #"{"number":4}"#)
        #expect(result.change == AgentChange(action: "Delete Wine", subject: "Ägidius"))
        let context = fixture.cellar.context
        #expect(try fixture.cellar.wine(number: 4) == nil)
        #expect(try context.fetchCount(FetchDescriptor<Bottle>()) == 4)
        #expect(try context.fetchCount(FetchDescriptor<WineGrape>()) == 3)
        #expect(try context.fetchCount(FetchDescriptor<Photo>()) == 0)
        #expect(try fixture.cellar.nextWineNumber() == 5)
        #expect(try fixture.cellar.lastImport() == nil)

        fixture.cellar.undoManager?.redo()
        fixture.cellar.undoManager?.undo()
        fixture.cellar.undoManager?.undo()
        #expect(try fixture.cellar.wines().count == 3)
        #expect(try context.fetchCount(FetchDescriptor<Bottle>()) == 4)
    }

    @Test func photosAreAddedAndRemoved() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        let wine = try fixture.wine(1)
        let data = makeJPEG(width: 40, height: 30).base64EncodedString()
        let result = try await fixture.call("add_photos", #"{"number":1,"photos":[{"name":"front.jpeg","data":"\#(data)"},{"name":"back.jpeg","data":"\#(data)"}]}"#)
        #expect(result.change == AgentChange(action: "Add Photos", subject: "Diel Eierfels 2023"))
        #expect(wine.orderedPhotos.map(\.fileName) == ["front.jpeg", "back.jpeg"])
        #expect(wine.orderedPhotos.map(\.isPrimary) == [true, false])
        #expect(try await fixture.failure("add_photos", #"{"number":1,"photos":[{"name":"a.txt","data":"aGVsbG8="}]}"#)
            == "The photo a.txt can’t be read as an image.")
        #expect(wine.orderedPhotos.count == 2)

        let main = try #require(wine.orderedPhotos.first)
        _ = try await fixture.answer("remove_photo", #"{"number":1,"photo":"\#(main.id)"}"#)
        #expect(wine.orderedPhotos.map(\.fileName) == ["back.jpeg"])
        #expect(wine.orderedPhotos.first?.isPrimary == true)
    }

    @Test func readingRecordsNothingAndNoToolUsesUndo() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        try fixture.photos(on: 1, ["a.jpeg"])
        for (name, arguments) in [("list_wines", "{}"), ("get_wine", #"{"number":1}"#), ("get_photo", #"{"number":1}"#),
                                  ("list_grapes", "{}"), ("get_import_guide", "{}")] {
            #expect(try await fixture.call(name, arguments).change == nil, "\(name)")
        }
        _ = try await fixture.answer("add_bottle", #"{"number":1}"#)
        _ = try await fixture.answer("mark_drunk", #"{"number":1}"#)
        _ = try await fixture.answer("update_wine", #"{"number":1,"rating":2}"#)
        _ = try await fixture.answer("delete_wine", #"{"number":2}"#)
        #expect(fixture.cellar.undoManager?.canUndo == false)
    }

    @Test func everyToolHasItsKind() {
        let tools = AgentToolCatalog().tools
        func names(_ kind: AgentTool.Kind) -> Set<String> { Set(tools.filter { $0.kind == kind }.map(\.name)) }
        #expect(names(.read) == ["list_wines", "get_wine", "get_photo", "list_grapes", "get_import_guide"])
        #expect(names(.destructive) == ["delete_wine", "remove_bottle", "remove_photo"])
        #expect(names(.change) == ["import_wines", "update_wine", "add_bottle", "mark_drunk", "set_drunk_date", "set_bottle_location", "add_photos"])
        let delete = tools.first { $0.name == "delete_wine" }?.json["annotations"]
        #expect(delete?["destructiveHint"]?.bool == true && delete?["readOnlyHint"]?.bool == false)
    }
}

@MainActor
struct AgentImportTests {
    private let jpeg = makeJPEG(width: 40, height: 30).base64EncodedString()

    private func bottle(_ producer: String, extra: String = "") -> String {
        #"{\#(extra)"wine":{"producer":"\#(producer)","vintage":2022,"import_confidence":0.8},"bottle":{"current_value":12}}"#
    }

    @Test func newWineSecondBottleAndNamedNumber() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        var events: [AgentImportEvent] = []
        let tools = AgentTools(context: fixture.cellar.context, onImport: { events.append($0) })
        let photo = #""photos":[{"name":"a.jpeg","data":"\#(jpeg)"}],"open_questions":["?","?"],"#
        let first = try await fixture.call("import_wines", #"{"bottles":[\#(bottle("Korrell", extra: photo))]}"#, with: tools)
        #expect(first.change == AgentChange(action: "Import Wines", subject: "Korrell 2022"))
        let answer = try JSONValue.decode(Data(try #require(Fixture.text(first)).utf8))
        #expect(answer["new_wines"]?.array?.first?["number"]?.int == 5)
        #expect(answer["new_wines"]?.array?.first?["link"]?.string == "schwips://wine/5")
        #expect(events.count == 2 && events.first == .started(bottles: 1, photos: 1))
        guard case .finished(let outcome) = events.last else { Issue.record("not finished"); return }
        #expect(outcome.newWineNumbers == [5] && outcome.openQuestionCount == 2)

        let second = try await fixture.answer("import_wines", #"{"bottles":[\#(bottle("korrell")),{"wine_number":1,"bottle":{}}]}"#)
        #expect(second["new_wines"]?.array?.isEmpty == true)
        #expect(second["added_to"]?.array?.compactMap { $0["number"]?.int } == [5, 1])
        #expect(try fixture.wine(5).inStockCount == 2 && fixture.wine(1).inStockCount == 3)
        #expect(fixture.cellar.undoManager?.canUndo == false)
    }

    @Test func theAnswerSaysWhichWinesKeptTheirOwn() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        let wine = #""wine":{"producer":"Diel","import_confidence":1,"rating":2,"user_notes":"Nett."}"#
        let answer = try await fixture.answer("import_wines", #"{"bottles":[{"wine_number":1,\#(wine),"bottle":{}}]}"#)
        let kept = try #require(answer["kept"]?.array)
        #expect(kept.count == 1)
        #expect(kept.first?["number"]?.int == 1)
        #expect(kept.first?["link"]?.string == "schwips://wine/1")
        #expect(kept.first?["fields"]?.array?.compactMap(\.string) == ["rating"])
        #expect(try fixture.wine(1).rating == 4)
        #expect(try fixture.wine(1).userNotes == "Nett.")

        let message = try await fixture.failure(
            "import_wines", #"{"bottles":[{"wine":{"producer":"A","import_confidence":1,"rating":6},"bottle":{}}]}"#
        )
        #expect(message == "Bottle 1: “rating” must be between 1 and 5.")
        #expect(try fixture.cellar.wines().count == 4)
    }

    @Test func theImportSchemaTakesRatingAndNotes() throws {
        let tool = try #require(AgentToolCatalog().tools.first { $0.name == "import_wines" })
        let wine = tool.inputSchema["properties"]?["bottles"]?["items"]?["properties"]?["wine"]?["properties"]
        #expect(wine?["rating"] != nil)
        #expect(wine?["user_notes"] != nil)
    }

    @Test func oneBadBottleAddsNothing() async throws {
        let fixture = try Fixture()
        let message = try await fixture.failure("import_wines", #"{"bottles":[\#(bottle("A")),\#(bottle(" ")),\#(bottle("C"))]}"#)
        #expect(message == "Bottle 2: “producer” must not be empty.")
        #expect(try fixture.cellar.wines().isEmpty)
        #expect(try fixture.cellar.importRecords().isEmpty)
    }

    @Test func switchedOffWhileShrinkingSavesNothing() async throws {
        let fixture = try Fixture()
        try fixture.sample()
        var events: [AgentImportEvent] = []
        var asked = 0
        // On when the call arrives, off once the photos are shrunk.
        let tools = AgentTools(
            context: fixture.cellar.context, mayWrite: { asked += 1; return asked == 1 }, onImport: { events.append($0) }
        )
        let photo = #""photos":[{"name":"a.jpeg","data":"\#(jpeg)"}],"#
        let result = try await fixture.call("import_wines", #"{"bottles":[\#(bottle("Korrell", extra: photo))]}"#, with: tools)
        #expect(Fixture.text(result) == AgentMessages().off && result.change == nil)
        #expect(events == [.started(bottles: 1, photos: 1), .failed])
        #expect(try fixture.cellar.wines().count == 4)
        #expect(try fixture.cellar.importRecords().isEmpty)

        let off = AgentTools(context: fixture.cellar.context, mayWrite: { false })
        _ = try await fixture.call("add_photos", #"{"number":1,"photos":[{"name":"a.jpeg","data":"\#(jpeg)"}]}"#, with: off)
        #expect(try fixture.wine(1).orderedPhotos.isEmpty)
    }
}

struct AgentPhotoPathTests {
    private func send(_ paths: [String], backend: FakeBackend) async -> [JSONRPCMessage] {
        let session = MCPSession(backend: backend, version: "1.0")
        return await session.handle(.request(id: .number(1), method: "tools/call", params: .fields([
            ("name", .string("add_photos")),
            ("arguments", .fields([("number", .number(1)), ("photos", .array(paths.map(JSONValue.string)))])),
        ])))
    }

    @Test func theHelperReadsTheFilesAndLeavesThem() async throws {
        let folder = try temporaryFolder()
        let file = folder.appending(path: "My Label.jpeg")
        let data = makeJPEG(width: 20, height: 20)
        try data.write(to: file)
        let backend = FakeBackend(.on)
        _ = await send([file.path], backend: backend)
        let sent = try #require(await backend.sent.last?.params?["arguments"]?["photos"]?.array?.first)
        #expect(sent["name"]?.string == "My Label.jpeg")
        #expect(sent["data"]?.string == data.base64EncodedString())
        #expect(try Data(contentsOf: file) == data)
    }

    @Test func aPathThatNamesNoFileFails() async throws {
        let folder = try temporaryFolder()
        for path in ["label.jpeg", folder.appending(path: "missing.jpeg").path, folder.path, "/dev/zero"] {
            let backend = FakeBackend(.on)
            let answer = await send([path], backend: backend)
            guard case .response(_, let result) = answer.last else { Issue.record("no answer"); continue }
            #expect(result["content"]?.array?.first?["text"]?.string == "The photo \(path) can’t be read.")
            #expect(await backend.sent.isEmpty)
        }
    }
}

/// The guidance, in both languages: the test runner has no catalog, so German
/// is read from the catalog file.
struct AgentGuidanceTests {
    @Test func instructionsAndDescriptionsFitClaudeCodesLimit() throws {
        #expect(AgentMessages().instructions.count < 2048)
        #expect(try german("agent.instructions").count < 2048)
        #expect(AgentMessages().instructions.contains("get_import_guide"))
        for tool in AgentToolCatalog().tools {
            #expect(tool.description.count < 2048, "\(tool.name)")
            #expect(try german(tool.description).count < 2048, "\(tool.name)")
        }
    }

    @Test func theGuideNamesEveryAllowedValue() throws {
        let text = ImportGuide().text
        let values = WineType.allCases.map(\.rawValue) + WineColor.allCases.map(\.rawValue)
            + Sweetness.allCases.map(\.rawValue) + Closure.allCases.map(\.rawValue)
        for value in values {
            #expect(text.contains("\(value) = "), "\(value)")
        }
        for key in ["grouping", "reading", "values", "designations", "grapes", "research", "sources", "matching", "importing", "list"] {
            #expect(try german("guide.\(key)").count > 100)
        }
    }

    @Test func theListRulesCarryTheScoreTableAndTheTwoQuestions() throws {
        let english = ImportGuide().text
        let germanRules = try german("guide.list")
        for text in [english, germanRules] {
            for stars in ["95–100 = 5", "90–94 = 4", "85–89 = 3", "80–84 = 2"] {
                #expect(text.contains(stars), "\(stars)")
            }
        }
        #expect(english.contains("below 80 = 1"))
        #expect(germanRules.contains("unter 80 = 1"))
        // Same bottles or additional ones, and research or not.
        #expect(english.contains("the same bottles or additional ones"))
        #expect(english.contains("whether to research what the list lacks or to take it as it is"))
        #expect(germanRules.contains("dieselben Flaschen oder zusätzliche"))
        #expect(germanRules.contains("ob du recherchieren sollst"))
    }
}

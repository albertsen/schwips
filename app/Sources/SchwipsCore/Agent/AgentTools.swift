import Foundation
import SwiftData

/// What an agent changed, as Settings names it, with the wine.
public struct AgentChange: Sendable, Equatable {
    public var action: String
    public var subject: String?

    public init(action: String, subject: String?) {
        self.action = action
        self.subject = subject
    }
}

/// A `tools/call` answer, and what it changed (nil for reads and failures).
public struct AgentToolResult: Sendable, Equatable {
    public var json: JSONValue
    public var change: AgentChange?

    public init(json: JSONValue, change: AgentChange? = nil) {
        self.json = json
        self.change = change
    }

    static func failure(_ message: String) -> AgentToolResult {
        AgentToolResult(json: MCPSession.errorResult(message))
    }
}

/// An agent's import, as the window's banner follows it.
public enum AgentImportEvent: Equatable, Sendable {
    case started(bottles: Int, photos: Int)
    case finished(ImportOutcome)
    case failed
}

/// The tools of `AgentToolCatalog`, run on the cellar with the window's rules
/// and messages. They change data through `Cellar` without an undo manager, so
/// nothing of an agent's is on the user's Edit → Undo.
@MainActor
public struct AgentTools {
    private let context: ModelContext
    private let messages: AgentMessages
    private let catalog: AgentToolCatalog
    private let guide: ImportGuide
    private let now: @MainActor () -> Date
    /// Asked after photos are shrunk: false once the server was switched off or
    /// the agent is gone, and then nothing is saved.
    private let mayWrite: @MainActor () -> Bool
    private let onImport: @MainActor (AgentImportEvent) -> Void

    public init(
        context: ModelContext, locale: Locale = .current,
        now: @escaping @MainActor () -> Date = { .now },
        mayWrite: @escaping @MainActor () -> Bool = { true },
        onImport: @escaping @MainActor (AgentImportEvent) -> Void = { _ in }
    ) {
        self.context = context
        messages = AgentMessages(locale: locale)
        catalog = AgentToolCatalog(locale: locale)
        guide = ImportGuide(locale: locale)
        self.now = now
        self.mayWrite = mayWrite
        self.onImport = onImport
    }

    /// `params` is the `tools/call` request's: `name` and `arguments`.
    public func call(_ params: JSONValue?) async -> AgentToolResult {
        let name = params?["name"]?.string ?? ""
        guard let tool = catalog.tools.first(where: { $0.name == name }) else {
            return .failure(messages.unknownTool(name))
        }
        let values = params?["arguments"]?.object ?? [:]
        if let unknown = values.keys.sorted().first(where: { !tool.argumentNames.contains($0) }) {
            return .failure(messages.unknownArgument(unknown))
        }
        do {
            let outcome = try await run(name, AgentArguments(values: values))
            let change = outcome.changed ? AgentChange(action: tool.title, subject: outcome.subject) : nil
            return AgentToolResult(json: outcome.json, change: change)
        } catch let failure as Failure {
            return .failure(failure.message)
        } catch let error as FieldError {
            return .failure(error.message)
        } catch let error as ImportError {
            return .failure(error.message)
        } catch {
            return .failure(error.localizedDescription)
        }
    }

    // MARK: Dispatch

    private struct Failure: Error {
        var message: String
    }

    /// A tool's answer, and whether it changed the cellar.
    private struct Outcome {
        var json: JSONValue
        var changed = false
        var subject: String?

        static func read(_ value: JSONValue) -> Outcome {
            Outcome(json: content([text(value.encodedString())]))
        }

        static func changed(_ value: JSONValue, subject: String?) -> Outcome {
            Outcome(json: content([text(value.encodedString())]), changed: true, subject: subject)
        }

        static func content(_ items: [JSONValue]) -> JSONValue {
            .fields([("content", .array(items))])
        }

        static func text(_ text: String) -> JSONValue {
            .fields([("type", .string("text")), ("text", .string(text))])
        }
    }

    private var cellar: Cellar { Cellar(context: context) }

    private var encoding: AgentEncoding { AgentEncoding(year: Day.currentYear(now: now())) }

    private func run(_ name: String, _ arguments: AgentArguments) async throws -> Outcome {
        switch name {
        case "list_wines": return try listWines(arguments)
        case "get_wine": return .read(encoding.full(try wine(arguments)))
        case "get_photo": return try await photo(arguments)
        case "list_grapes": return try listGrapes()
        case "get_import_guide": return Outcome(json: Outcome.content([Outcome.text(guide.text)]))
        case "import_wines": return try await importWines(arguments)
        case "update_wine": return try updateWine(arguments)
        case "add_bottle": return try addBottle(arguments)
        case "mark_drunk": return try markDrunk(arguments)
        case "set_drunk_date": return try setDrunkDate(arguments)
        case "set_bottle_location": return try setLocation(arguments)
        case "add_photos": return try await addPhotos(arguments)
        case "delete_wine": return try deleteWine(arguments)
        case "remove_bottle": return try removeBottle(arguments)
        case "remove_photo": return try removePhoto(arguments)
        default: throw Failure(message: messages.unknownTool(name))
        }
    }

    // MARK: Finding what a call names

    private func wine(_ arguments: AgentArguments) throws -> Wine {
        let number = try arguments.requiredInt("number")
        guard let wine = try cellar.wine(number: number) else { throw Failure(message: messages.unknownWine(number)) }
        return wine
    }

    private func bottle(_ arguments: AgentArguments, of wine: Wine) throws -> Bottle {
        let id = UUID(uuidString: try arguments.requiredString("bottle"))
        guard let bottle = wine.allBottles.first(where: { $0.id == id }) else {
            throw Failure(message: messages.unknownBottle(wine: wine.number))
        }
        return bottle
    }

    private func photo(_ arguments: AgentArguments, of wine: Wine) throws -> Photo {
        let id = UUID(uuidString: try arguments.requiredString("photo"))
        guard let photo = (wine.photos ?? []).first(where: { $0.id == id }) else {
            throw Failure(message: messages.unknownPhoto(wine: wine.number))
        }
        return photo
    }

    /// A day given as "2026-11-23".
    private func day(_ text: String) throws -> Date {
        guard let day = Day.parse(day: text) else { throw AgentArguments.notAllowed("date") }
        return day
    }

    // MARK: Reading

    private func listWines(_ arguments: AgentArguments) throws -> Outcome {
        let wines = try cellar.wines()
        var query = CellarQuery(list: .inStock, year: Day.currentYear(now: now()))
        if let id = try arguments.string("list") {
            guard let entry = AgentToolCatalog.lists.first(where: { $0.id == id }) else {
                throw AgentArguments.notAllowed("list")
            }
            query.list = entry.list
        }
        query.search = try arguments.string("search") ?? ""
        if let id = try arguments.string("sort") {
            guard let entry = AgentToolCatalog.sortFields.first(where: { $0.id == id }) else {
                throw AgentArguments.notAllowed("sort")
            }
            query.sort.field = entry.field
        }
        query.sort.ascending = try arguments.bool("ascending") ?? true
        query.filters[.color] = try arguments.choice("color", WineColor.self)?.rawValue
        query.filters[.wineType] = try arguments.choice("wine_type", WineType.self)?.rawValue
        if let name = try arguments.string("grape") {
            // A synonym means its grape, which is what the filter offers.
            let grape = GrapeIndex(try cellar.grapes()).find(name)
            query.filters[.grape] = grape?.name ?? name
        }
        for (key, facet) in [("country", FilterFacet.country), ("region", .region), ("producer", .producer)] {
            guard let text = try arguments.string(key) else { continue }
            // The stored spelling, whatever case or accents the agent used.
            let folded = TextFolding.fold(text)
            let stored = wines.lazy.flatMap { CellarQuery.values(of: $0, for: facet) }.first { TextFolding.fold($0) == folded }
            query.filters[facet] = stored ?? text
        }
        if let price = try arguments.int("price") {
            guard price >= 0 else { throw AgentArguments.notAllowed("price") }
            query.filters[.price] = String(price / 10 * 10)
        }
        if let rating = try arguments.int("rating") {
            guard (1...5).contains(rating) else { throw AgentArguments.notAllowed("rating") }
            query.filters[.rating] = String(rating)
        }
        let results = query.results(wines)
        return .read(.fields([
            ("list", .string(query.list.title)),
            ("count", .integer(results.count)),
            ("bottles_in_stock", .integer(CellarQuery.bottleCount(results))),
            ("wines", .array(results.map(encoding.summary))),
        ]))
    }

    private func photo(_ arguments: AgentArguments) async throws -> Outcome {
        let wine = try wine(arguments)
        guard let main = wine.orderedPhotos.first else { throw Failure(message: messages.noPhotos(wine: wine.number)) }
        let photo = arguments.has("photo") ? try photo(arguments, of: wine) : main
        let about = JSONValue.fields([
            ("wine", encoding.reference(wine)), ("photo", encoding.photo(photo)),
        ]).encodedString()
        guard let data = photo.imageData else { throw Failure(message: messages.noPhotos(wine: wine.number)) }
        let image = try await PhotoShrinker.preview(data)
        return Outcome(json: Outcome.content([
            .fields([("type", .string("image")), ("data", .string(image.base64EncodedString())), ("mimeType", .string("image/jpeg"))]),
            Outcome.text(about),
        ]))
    }

    private func listGrapes() throws -> Outcome {
        let grapes = try cellar.grapes().sorted { TextFolding.compare($0.name, $1.name) == .orderedAscending }
        return .read(.fields([("grapes", .array(grapes.map(encoding.grape)))]))
    }

    // MARK: Editing a wine

    private func updateWine(_ arguments: AgentArguments) throws -> Outcome {
        let wine = try wine(arguments)
        var update = WineUpdate()
        for field in WineField.allCases where field != .drinkingWindow && arguments.has(field.rawValue) {
            switch field {
            case .vintage, .abv, .price: update.fields[field] = try arguments.typed(field.rawValue)
            default: update.fields[field] = try arguments.string(field.rawValue) ?? ""
            }
        }
        // The window edits the drinking window as one value; a year not given stays.
        if arguments.has("drink_from") || arguments.has("drink_until") {
            let from = try arguments.typed("drink_from") ?? wine.drinkFrom.map(String.init) ?? ""
            let until = try arguments.typed("drink_until") ?? wine.drinkUntil.map(String.init) ?? ""
            update.fields[.drinkingWindow] = "\(from)-\(until)"
        }
        if arguments.has("rating") { update.rating = .some(try arguments.int("rating")) }
        if arguments.has("residual_sugar_gl") { update.residualSugar = .some(try arguments.number("residual_sugar_gl")) }
        if arguments.has("acidity_gl") { update.acidity = .some(try arguments.number("acidity_gl")) }
        if arguments.has("is_organic") { update.isOrganic = .some(try arguments.bool("is_organic")) }
        if arguments.has("is_vegan") { update.isVegan = .some(try arguments.bool("is_vegan")) }
        if arguments.has("external_links") {
            update.externalLinks = try (arguments.list("external_links") ?? []).map { link in
                guard let text = link.string else { throw AgentArguments.notAllowed("external_links") }
                return text
            }
        }
        if arguments.has("grapes") {
            let list = JSONValue.array(try arguments.list("grapes") ?? [])
            do {
                update.grapes = try JSONDecoder().decode([GrapeEntry].self, from: list.encodedData())
            } catch let error as DecodingError {
                throw Failure(message: DecodingMessage.text(for: error))
            }
        }
        update.source = try arguments.choice("source", Provenance.self)
        let changed = try cellar.update(wine, with: update, now: now())
        let answer = encoding.full(wine)
        return changed ? .changed(answer, subject: wine.fullName) : .read(answer)
    }

    // MARK: Bottles

    private func addBottle(_ arguments: AgentArguments) throws -> Outcome {
        let wine = try wine(arguments)
        try cellar.addBottle(to: wine, now: now())
        return .changed(encoding.full(wine), subject: wine.fullName)
    }

    private func markDrunk(_ arguments: AgentArguments) throws -> Outcome {
        let wine = try wine(arguments)
        let bottle: Bottle
        if try arguments.string("bottle") != nil {
            bottle = try self.bottle(arguments, of: wine)
        } else if let first = wine.inStockBottles.first {
            bottle = first
        } else {
            throw Failure(message: messages.noBottleInStock(wine: wine.number))
        }
        guard bottle.status == .inStock else { throw Failure(message: messages.onlyInStockCanBeDrunk) }
        let day = try arguments.string("date").map(day) ?? now()
        try cellar.markDrunk(bottle, on: day, now: now())
        return .changed(encoding.full(wine), subject: wine.fullName)
    }

    private func setDrunkDate(_ arguments: AgentArguments) throws -> Outcome {
        let wine = try wine(arguments)
        let bottle = try bottle(arguments, of: wine)
        guard bottle.status == .consumed else { throw Failure(message: messages.onlyDrunkHasADate) }
        let day = try day(try arguments.requiredString("date"))
        let before = bottle.drunkOn
        try cellar.setDrunkDate(day, of: bottle, now: now())
        let answer = encoding.full(wine)
        return bottle.drunkOn != before ? .changed(answer, subject: wine.fullName) : .read(answer)
    }

    private func setLocation(_ arguments: AgentArguments) throws -> Outcome {
        let wine = try wine(arguments)
        let bottle = try bottle(arguments, of: wine)
        guard arguments.has("location") else {
            throw AgentArguments.error("location", String(localized: "is missing."))
        }
        let before = bottle.location
        try cellar.setLocation(try arguments.string("location") ?? "", of: bottle, now: now())
        let answer = encoding.full(wine)
        return bottle.location != before ? .changed(answer, subject: wine.fullName) : .read(answer)
    }

    private func removeBottle(_ arguments: AgentArguments) throws -> Outcome {
        let wine = try wine(arguments)
        let bottle = try bottle(arguments, of: wine)
        guard bottle.status == .inStock else { throw Failure(message: messages.onlyInStockCanBeRemoved) }
        try cellar.removeBottle(bottle)
        return .changed(encoding.full(wine), subject: wine.fullName)
    }

    // MARK: Photos

    private func addPhotos(_ arguments: AgentArguments) async throws -> Outcome {
        _ = try wine(arguments)
        guard let list = try arguments.list("photos"), !list.isEmpty else {
            throw AgentArguments.error("photos", String(localized: "must not be empty."))
        }
        let photos: [ImportPhoto]
        do {
            photos = try JSONDecoder().decode([ImportPhoto].self, from: JSONValue.array(list).encodedData())
        } catch let error as DecodingError {
            throw Failure(message: DecodingMessage.text(for: error))
        }
        let prepared = try await CellarImporter.prepare([photos]).first ?? []
        guard mayWrite() else { throw Failure(message: messages.off) }
        // Looked up again: it may have been deleted while the photos shrank.
        let wine = try wine(arguments)
        try cellar.addPhotos(prepared.map { ($0.name, $0.image) }, to: wine, now: now())
        return .changed(encoding.full(wine), subject: wine.fullName)
    }

    private func removePhoto(_ arguments: AgentArguments) throws -> Outcome {
        let wine = try wine(arguments)
        let photo = try photo(arguments, of: wine)
        try cellar.removePhoto(photo, from: wine, now: now())
        return .changed(encoding.full(wine), subject: wine.fullName)
    }

    // MARK: Deleting and importing

    private func deleteWine(_ arguments: AgentArguments) throws -> Outcome {
        let wine = try wine(arguments)
        let reference = encoding.reference(wine)
        let name = wine.fullName
        try cellar.delete(wine, now: now())
        return .changed(.fields([("deleted", reference)]), subject: name)
    }

    private func importWines(_ arguments: AgentArguments) async throws -> Outcome {
        let request = try ImportRequest.decode(arguments.json)
        let photos = request.bottles.map { $0.photos ?? [] }
        guard mayWrite() else { throw Failure(message: messages.off) }
        onImport(.started(bottles: request.bottles.count, photos: photos.reduce(0) { $0 + $1.count }))
        let outcome: ImportOutcome
        do {
            let prepared = try await CellarImporter.prepare(photos)
            guard mayWrite() else { throw Failure(message: messages.off) }
            outcome = try cellar.importBottles(request, photos: prepared, now: now())
        } catch {
            onImport(.failed)
            throw error
        }
        onImport(.finished(outcome))

        func references(_ numbers: [Int]) throws -> JSONValue {
            .array(try numbers.compactMap { try cellar.wine(number: $0) }.map(encoding.reference))
        }
        let kept = try outcome.kept.compactMap { entry -> JSONValue? in
            guard let wine = try cellar.wine(number: entry.number),
                  var reference = encoding.reference(wine).object else { return nil }
            reference["fields"] = .array(entry.fields.map(JSONValue.string))
            return .object(reference)
        }
        let numbers = outcome.newWineNumbers + outcome.matchedWineNumbers
        let subject = numbers.count == 1 ? try cellar.wine(number: numbers[0])?.fullName : nil
        return .changed(.fields([
            ("imported_bottles", .integer(outcome.bottleCount)),
            ("photos", .integer(outcome.photoCount)),
            ("new_wines", try references(outcome.newWineNumbers)),
            ("added_to", try references(outcome.matchedWineNumbers)),
            ("kept", .array(kept)),
            ("open_questions", .integer(outcome.openQuestionCount)),
        ]), subject: subject)
    }
}

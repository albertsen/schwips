import Foundation
import SwiftData

/// The undoable part of the cellar as values: every wine's own fields and every
/// bottle. Photos, grapes and import records are left out, because no
/// undoable action changes them (imports are not undoable).
struct CellarSnapshot: Equatable, Sendable {
    var wines: [UUID: WineRecord]
    var bottles: [UUID: BottleRecord]

    struct WineRecord: Equatable, Sendable {
        var producer: String
        var name: String?
        var vintage: Int?
        var wineTypeRaw: String?
        var colorRaw: String?
        var sweetnessRaw: String?
        var qualityLevel: String?
        var region: String?
        var country: String?
        var appellation: String?
        var vineyard: String?
        var abv: Double?
        var drinkFrom: Int?
        var drinkUntil: Int?
        var notes: String?
        var userNotes: String?
        var foodPairing: String?
        var servingTemp: String?
        var closureRaw: String?
        var dataSourcesJSON: String?
        var rating: Int?
        var updatedAt: Date

        init(_ wine: Wine) {
            producer = wine.producer
            name = wine.name
            vintage = wine.vintage
            wineTypeRaw = wine.wineTypeRaw
            colorRaw = wine.colorRaw
            sweetnessRaw = wine.sweetnessRaw
            qualityLevel = wine.qualityLevel
            region = wine.region
            country = wine.country
            appellation = wine.appellation
            vineyard = wine.vineyard
            abv = wine.abv
            drinkFrom = wine.drinkFrom
            drinkUntil = wine.drinkUntil
            notes = wine.notes
            userNotes = wine.userNotes
            foodPairing = wine.foodPairing
            servingTemp = wine.servingTemp
            closureRaw = wine.closureRaw
            dataSourcesJSON = wine.dataSourcesJSON
            rating = wine.rating
            updatedAt = wine.updatedAt
        }

        /// Writes the values that differ between `from` and this record, and
        /// leaves every other value of `wine` as it is now.
        func apply(changesSince from: WineRecord, to wine: Wine) {
            let write = Writer(from: from, to: self, model: wine)
            write(\.producer, \.producer)
            write(\.name, \.name)
            write(\.vintage, \.vintage)
            write(\.wineTypeRaw, \.wineTypeRaw)
            write(\.colorRaw, \.colorRaw)
            write(\.sweetnessRaw, \.sweetnessRaw)
            write(\.qualityLevel, \.qualityLevel)
            write(\.region, \.region)
            write(\.country, \.country)
            write(\.appellation, \.appellation)
            write(\.vineyard, \.vineyard)
            write(\.abv, \.abv)
            write(\.drinkFrom, \.drinkFrom)
            write(\.drinkUntil, \.drinkUntil)
            write(\.notes, \.notes)
            write(\.userNotes, \.userNotes)
            write(\.foodPairing, \.foodPairing)
            write(\.servingTemp, \.servingTemp)
            write(\.closureRaw, \.closureRaw)
            write(\.rating, \.rating)
            applyProvenance(changesSince: from, to: wine)
            write.unlessChangedSince(\.updatedAt, \.updatedAt)
        }

        /// The provenance map is written back key by key, so a source recorded
        /// for another field since then stays.
        private func applyProvenance(changesSince from: WineRecord, to wine: Wine) {
            guard dataSourcesJSON != from.dataSourcesJSON else { return }
            let old = Provenance.map(from.dataSourcesJSON)
            let new = Provenance.map(dataSourcesJSON)
            var sources = wine.dataSources
            for key in Set(old.keys).union(new.keys) where old[key] != new[key] {
                sources[key] = new[key]
            }
            if sources.isEmpty {
                wine.dataSourcesJSON = nil
            } else {
                wine.dataSources = sources
            }
        }
    }

    struct BottleRecord: Equatable, Sendable {
        var wineID: UUID?
        var sizeML: Int
        var location: String?
        var purchaseDate: Date?
        var purchasePrice: Double?
        var vendor: String?
        var price: Double?
        var statusRaw: String
        var drunkOn: Date?
        var personalRating: Int?
        var createdAt: Date
        var updatedAt: Date

        init(_ bottle: Bottle) {
            wineID = bottle.wine?.id
            sizeML = bottle.sizeML
            location = bottle.location
            purchaseDate = bottle.purchaseDate
            purchasePrice = bottle.purchasePrice
            vendor = bottle.vendor
            price = bottle.price
            statusRaw = bottle.statusRaw
            drunkOn = bottle.drunkOn
            personalRating = bottle.personalRating
            createdAt = bottle.createdAt
            updatedAt = bottle.updatedAt
        }

        /// Writes every value, for a bottle that is created again.
        func apply(to bottle: Bottle) {
            bottle.sizeML = sizeML
            bottle.location = location
            bottle.purchaseDate = purchaseDate
            bottle.purchasePrice = purchasePrice
            bottle.vendor = vendor
            bottle.price = price
            bottle.statusRaw = statusRaw
            bottle.drunkOn = drunkOn
            bottle.personalRating = personalRating
            bottle.createdAt = createdAt
            bottle.updatedAt = updatedAt
        }

        /// Writes the values that differ between `from` and this record.
        func apply(changesSince from: BottleRecord, to bottle: Bottle) {
            let write = Writer(from: from, to: self, model: bottle)
            write(\.sizeML, \.sizeML)
            write(\.location, \.location)
            write(\.purchaseDate, \.purchaseDate)
            write(\.purchasePrice, \.purchasePrice)
            write(\.vendor, \.vendor)
            write(\.price, \.price)
            write(\.statusRaw, \.statusRaw)
            write(\.drunkOn, \.drunkOn)
            write(\.personalRating, \.personalRating)
            write(\.createdAt, \.createdAt)
            write.unlessChangedSince(\.updatedAt, \.updatedAt)
        }
    }

    @MainActor
    static func capture(_ context: ModelContext) -> CellarSnapshot {
        let wines = (try? context.fetch(FetchDescriptor<Wine>())) ?? []
        let bottles = (try? context.fetch(FetchDescriptor<Bottle>())) ?? []
        return CellarSnapshot(
            wines: Dictionary(wines.map { ($0.id, WineRecord($0)) }, uniquingKeysWith: { first, _ in first }),
            bottles: Dictionary(bottles.map { ($0.id, BottleRecord($0)) }, uniquingKeysWith: { first, _ in first })
        )
    }

}

/// Writes single values of a record to its model object.
private struct Writer<Record, Model: AnyObject> {
    let from: Record
    let to: Record
    let model: Model

    func callAsFunction<Value: Equatable>(
        _ value: KeyPath<Record, Value>, _ property: ReferenceWritableKeyPath<Model, Value>
    ) {
        if from[keyPath: value] != to[keyPath: value] { model[keyPath: property] = to[keyPath: value] }
    }

    /// For the change date: a later change keeps its own.
    func unlessChangedSince<Value: Equatable>(
        _ value: KeyPath<Record, Value>, _ property: ReferenceWritableKeyPath<Model, Value>
    ) {
        if model[keyPath: property] == from[keyPath: value] { self(value, property) }
    }
}

extension Provenance {
    /// The stored provenance map, as `Wine.dataSources` reads it.
    fileprivate static func map(_ json: String?) -> [String: Provenance] {
        guard let data = json?.data(using: .utf8),
              let raw = try? JSONDecoder().decode([String: String].self, from: data) else { return [:] }
        return raw.compactMapValues(Provenance.init(rawValue:))
    }
}

/// What one action changed: the wines and bottles whose values differ (with
/// both sides), bottles to recreate and bottles to delete. Only the values the
/// action changed are written, so anything that changed meanwhile (an import,
/// an agent, another action) survives an undo, also on the same wine or bottle.
struct CellarDiff: Sendable {
    struct Change<Record: Equatable & Sendable>: Sendable {
        var from: Record
        var to: Record
    }

    var wines: [UUID: Change<CellarSnapshot.WineRecord>] = [:]
    var insertBottles: [UUID: CellarSnapshot.BottleRecord] = [:]
    var deleteBottles: Set<UUID> = []
    var updateBottles: [UUID: Change<CellarSnapshot.BottleRecord>] = [:]

    /// The change that turns `from` into `to`.
    init(from: CellarSnapshot, to: CellarSnapshot) {
        for (id, record) in to.wines {
            if let old = from.wines[id], old != record { wines[id] = Change(from: old, to: record) }
        }
        for (id, record) in to.bottles {
            if let old = from.bottles[id] {
                if old != record { updateBottles[id] = Change(from: old, to: record) }
            } else {
                insertBottles[id] = record
            }
        }
        deleteBottles = Set(from.bottles.keys).subtracting(to.bottles.keys)
    }

    var isEmpty: Bool {
        wines.isEmpty && insertBottles.isEmpty && deleteBottles.isEmpty && updateBottles.isEmpty
    }

    /// Writes the change and returns the deleted bottles as they were, so the
    /// opposite step recreates them with whatever changed them since.
    @MainActor
    @discardableResult
    func apply(to context: ModelContext) -> [UUID: CellarSnapshot.BottleRecord] {
        let wines = Dictionary(
            ((try? context.fetch(FetchDescriptor<Wine>())) ?? []).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        for (id, change) in self.wines {
            guard let wine = wines[id] else { continue }
            change.to.apply(changesSince: change.from, to: wine)
            // The match key follows from the values, some of which may have
            // changed since the action.
            wine.signature = Signature.compute(wine.signatureInput)
        }
        let bottles = Dictionary(
            ((try? context.fetch(FetchDescriptor<Bottle>())) ?? []).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        for (id, change) in updateBottles {
            if let bottle = bottles[id] { change.to.apply(changesSince: change.from, to: bottle) }
        }
        var deleted: [UUID: CellarSnapshot.BottleRecord] = [:]
        for id in deleteBottles {
            guard let bottle = bottles[id] else { continue }
            deleted[id] = CellarSnapshot.BottleRecord(bottle)
            context.delete(bottle)
        }
        for (id, record) in insertBottles where bottles[id] == nil {
            guard let wineID = record.wineID, let wine = wines[wineID] else { continue }
            let bottle = Bottle(wine: wine)
            bottle.id = id
            context.insert(bottle)
            record.apply(to: bottle)
        }
        return deleted
    }
}

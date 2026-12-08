import Foundation
import SwiftData

// The operations only agents have: several values at once, grapes and other
// imported facts, photos and deleting a wine. None of them is on Edit → Undo
// (`CellarSnapshot` holds neither grapes nor photos), so they save directly.

/// A change to one wine: only what is given changes.
public struct WineUpdate: Sendable {
    /// The window's fields, as typed there: an empty text removes the value.
    public var fields: [WineField: String] = [:]
    /// `.some(nil)` removes a value, `nil` leaves it.
    public var rating: Int??
    public var residualSugar: Double??
    public var acidity: Double??
    public var isOrganic: Bool??
    public var isVegan: Bool??
    public var externalLinks: [String]?
    public var grapes: [GrapeEntry]?
    /// Where changed facts come from. Rating and notes are the user's own.
    public var source: Provenance?

    public init() {}
}

extension Cellar {
    /// Saves every value of `update`, or none. Returns whether anything changed.
    @discardableResult
    public func update(_ wine: Wine, with update: WineUpdate, now: Date = .now) throws -> Bool {
        // Everything is checked before anything is written.
        var edits: [(field: WineField, value: FieldValue)] = []
        for field in WineField.allCases {
            guard let raw = update.fields[field] else { continue }
            let value = try field.parse(raw, currentYear: Day.currentYear(now: now))
            if case .text(let text?) = value, !field.allows(text) { throw Self.notAllowed(field.rawValue) }
            if differs(value, from: field, of: wine) { edits.append((field, value)) }
        }
        if case .some(let rating?) = update.rating, !(1...5).contains(rating) {
            throw FieldError(String(localized: "“\("rating")” \(String(localized: "must be between 1 and 5."))"))
        }
        if case .some(let value?) = update.residualSugar, value < 0 { throw Self.notAllowed("residual_sugar_gl") }
        if case .some(let value?) = update.acidity, value < 0 { throw Self.notAllowed("acidity_gl") }
        for grape in update.grapes ?? [] {
            if grape.canonical.trimmingCharacters(in: .whitespaces).isEmpty {
                throw FieldError(String(localized: "“\("canonical")” \(String(localized: "must not be empty."))"))
            }
            if let percentage = grape.percentage, !(0...100).contains(percentage) { throw Self.notAllowed("percentage") }
        }
        if edits.contains(where: { $0.field == .price }), wine.allBottles.isEmpty {
            throw FieldError(String(localized: "Wine \(String(wine.number)) has no bottle to carry a price."))
        }

        var facts: [String] = edits.filter { $0.field != .userNotes }.flatMap(\.field.provenanceKeys)
        if let value = update.residualSugar, value != wine.residualSugar { facts.append("residual_sugar_gl") }
        if let value = update.acidity, value != wine.acidity { facts.append("acidity_gl") }
        if let value = update.isOrganic, value != wine.isOrganic { facts.append("is_organic") }
        if let value = update.isVegan, value != wine.isVegan { facts.append("is_vegan") }
        if let links = update.externalLinks, links != wine.externalLinks { facts.append("external_links") }
        let grapesChange = try update.grapes.map { try grapesDiffer($0, from: wine) } ?? false
        if grapesChange { facts.append("grapes") }
        let ratingChanges = update.rating.map { $0 != wine.rating } ?? false

        guard !edits.isEmpty || !facts.isEmpty || ratingChanges else { return false }
        if !facts.isEmpty, update.source == nil {
            throw FieldError(String(localized: "“\("source")” \(String(localized: "is missing."))"))
        }

        do {
            for edit in edits { write(edit.value, to: edit.field, of: wine, now: now) }
            if let value = update.rating { wine.rating = value }
            if let value = update.residualSugar { wine.residualSugar = value }
            if let value = update.acidity { wine.acidity = value }
            if let value = update.isOrganic { wine.isOrganic = value }
            if let value = update.isVegan { wine.isVegan = value }
            if let links = update.externalLinks { wine.externalLinksJSON = Self.json(links) }
            var grapeNames = wine.canonicalGrapeNames
            if grapesChange, let entries = update.grapes {
                grapeNames = try replaceGrapes(of: wine, with: entries)
            }
            var sources = wine.dataSources
            if let source = update.source {
                for key in facts { sources[key] = source }
            }
            if edits.contains(where: { $0.field == .userNotes }) { sources[WineField.userNotes.rawValue] = .user }
            wine.dataSources = sources
            if grapesChange || edits.contains(where: { $0.field.isIdentity }) {
                var input = wine.signatureInput
                input.grapes = grapeNames
                wine.signature = Signature.compute(input)
            }
            wine.updatedAt = now
            try save()
        } catch {
            context.rollback()
            throw error
        }
        return true
    }

    /// Deletes a wine with its bottles, grape links and photos. The ledger
    /// keeps its number, so no other wine gets it and old links stay unknown.
    public func delete(_ wine: Wine, now: Date = .now) throws {
        let record = ImportRecord(fileName: "deleted-\(UUID().uuidString)", fileModified: nil, status: .skipped)
        record.newWineNumbers = String(wine.number)
        record.finishedAt = now
        do {
            context.insert(record)
            context.delete(wine)
            try save()
        } catch {
            context.rollback()
            throw error
        }
    }

    /// Adds shrunk photos after the wine's own; the first becomes the main one
    /// when the wine has none.
    public func addPhotos(_ photos: [(name: String, image: PhotoShrinker.Result)], to wine: Wine, now: Date = .now) throws {
        let existing = wine.photos ?? []
        let start = (existing.map(\.position).max() ?? -1) + 1
        let needsPrimary = !existing.contains(where: \.isPrimary)
        do {
            for (offset, entry) in photos.enumerated() {
                let photo = Photo(fileName: entry.name)
                photo.imageData = entry.image.image
                photo.thumbnailData = entry.image.thumbnail
                photo.position = start + offset
                photo.isPrimary = needsPrimary && offset == 0
                photo.createdAt = now
                context.insert(photo)
                photo.wine = wine
            }
            wine.updatedAt = now
            try save()
        } catch {
            context.rollback()
            throw error
        }
    }

    /// Removes a photo; when it was the main one, the next one takes over.
    public func removePhoto(_ photo: Photo, from wine: Wine, now: Date = .now) throws {
        let next = wine.orderedPhotos.first { $0.id != photo.id }
        do {
            if photo.isPrimary { next?.isPrimary = true }
            context.delete(photo)
            wine.updatedAt = now
            try save()
        } catch {
            context.rollback()
            throw error
        }
    }

    // MARK: Parts of an update

    private static func notAllowed(_ key: String) -> FieldError {
        FieldError(String(localized: "“\(key)” \(String(localized: "has a value that isn’t allowed."))"))
    }

    private func differs(_ value: FieldValue, from field: WineField, of wine: Wine) -> Bool {
        if field == .price, case .decimal(let price) = value {
            return wine.allBottles.isEmpty ? price != nil : wine.allBottles.contains { $0.price != price }
        }
        return value != current(field, of: wine)
    }

    private func current(_ field: WineField, of wine: Wine) -> FieldValue {
        switch field {
        case .producer: .text(wine.producer)
        case .name: .text(wine.name)
        case .qualityLevel: .text(wine.qualityLevel)
        case .appellation: .text(wine.appellation)
        case .region: .text(wine.region)
        case .country: .text(wine.country)
        case .vineyard: .text(wine.vineyard)
        case .servingTemp: .text(wine.servingTemp)
        case .foodPairing: .text(wine.foodPairing)
        case .notes: .text(wine.notes)
        case .userNotes: .text(wine.userNotes)
        case .wineType: .text(wine.wineTypeRaw)
        case .color: .text(wine.colorRaw)
        case .sweetness: .text(wine.sweetnessRaw)
        case .closure: .text(wine.closureRaw)
        case .vintage: .integer(wine.vintage)
        case .abv: .decimal(wine.abv)
        case .price: .decimal(wine.price)
        case .drinkingWindow: .range(wine.drinkFrom, wine.drinkUntil)
        }
    }

    private func grapesDiffer(_ entries: [GrapeEntry], from wine: Wine) throws -> Bool {
        let old = wine.orderedGrapes
        guard old.count == entries.count else { return true }
        let index = GrapeIndex(try grapes())
        return zip(old, entries).contains { link, entry in
            guard let grape = index.find(entry.canonical), grape === link.grape else { return true }
            return GrapeIndex.labelName(of: entry, for: grape) != link.labelName || link.percentage != entry.percentage
        }
    }

    /// Returns the canonical names, for the match key.
    private func replaceGrapes(of wine: Wine, with entries: [GrapeEntry]) throws -> [String] {
        var index = GrapeIndex(try grapes())
        for link in wine.orderedGrapes {
            link.wine = nil
            context.delete(link)
        }
        return entries.enumerated().map { position, entry in
            let (grape, label) = index.resolve(entry, in: context)
            let link = WineGrape()
            link.position = position
            link.labelName = label
            link.percentage = entry.percentage
            context.insert(link)
            link.wine = wine
            link.grape = grape
            return grape.name
        }
    }
}

extension WineField {
    /// Whether a choice field takes this raw value; every other field takes any.
    func allows(_ raw: String) -> Bool {
        switch self {
        case .wineType: WineType(rawValue: raw) != nil
        case .color: WineColor(rawValue: raw) != nil
        case .sweetness: Sweetness(rawValue: raw) != nil
        case .closure: Closure(rawValue: raw) != nil
        default: true
        }
    }
}

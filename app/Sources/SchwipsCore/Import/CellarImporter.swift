import Foundation
import SwiftData

/// What an import added, for the banner, Settings and the ledger.
public struct ImportOutcome: Equatable, Sendable {
    public var bottleCount = 0
    public var photoCount = 0
    public var openQuestionCount = 0
    /// Numbers of the wines this import created, in order.
    public var newWineNumbers: [Int] = []
    /// Numbers of existing wines that got a bottle, in order.
    public var matchedWineNumbers: [Int] = []
    /// Wines whose rating or notes stayed because they differed from the
    /// imported ones, in order.
    public var kept: [Kept] = []

    public struct Kept: Equatable, Sendable {
        public var number: Int
        /// `rating`, `user_notes` or both.
        public var fields: [String]
    }

    mutating func keep(_ fields: [String], of number: Int) {
        guard !fields.isEmpty else { return }
        if let index = kept.firstIndex(where: { $0.number == number }) {
            kept[index].fields += fields.filter { !kept[index].fields.contains($0) }
        } else {
            kept.append(Kept(number: number, fields: fields))
        }
    }
}

/// A photo shrunk for the store, with its file's name.
public struct PreparedPhoto: Sendable {
    public var name: String
    public var image: PhotoShrinker.Result
}

/// The two halves of an import. `prepare` shrinks the photos off the main
/// actor; `Cellar.importBottles` then writes everything in one save.
public enum CellarImporter {
    /// Shrinks every list of photos, keeping the lists and their order.
    @concurrent
    public static func prepare(_ lists: [[ImportPhoto]]) async throws(ImportError) -> [[PreparedPhoto]] {
        do {
            return try await withThrowingTaskGroup(of: (Int, Int, PreparedPhoto).self) { group in
                for (list, photos) in lists.enumerated() {
                    for (position, photo) in photos.enumerated() {
                        group.addTask {
                            do {
                                let image = try await PhotoShrinker.shrink(photo.data)
                                return (list, position, PreparedPhoto(name: photo.name, image: image))
                            } catch {
                                throw ImportError(String(localized: "The photo \(photo.name) can’t be read as an image."))
                            }
                        }
                    }
                }
                var found: [[Int: PreparedPhoto]] = lists.map { _ in [:] }
                for try await (list, position, photo) in group { found[list][position] = photo }
                return found.map { list in list.keys.sorted().compactMap { list[$0] } }
            }
        } catch let error as ImportError {
            throw error
        } catch {
            throw ImportError(error.localizedDescription)
        }
    }
}

extension Cellar {
    /// Imports the bottles with their shrunk photos (one list per bottle), all
    /// or nothing, and records the import in the ledger. Not undoable.
    @discardableResult
    public func importBottles(
        _ request: ImportRequest, photos: [[PreparedPhoto]], now: Date = .now
    ) throws(ImportError) -> ImportOutcome {
        do {
            let outcome = try write(request, photos: photos, now: now)
            let record = ImportRecord(fileName: "agent-\(UUID().uuidString)", fileModified: nil, status: .imported)
            context.insert(record)
            record.bottleCount = outcome.bottleCount
            record.photoCount = outcome.photoCount
            record.newWineCount = outcome.newWineNumbers.count
            record.newWineNumbers = outcome.newWineNumbers.map(String.init).joined(separator: ",")
            record.matchedWineNumbers = outcome.matchedWineNumbers.map(String.init).joined(separator: ",")
            record.openQuestionCount = outcome.openQuestionCount
            record.finishedAt = now
            try context.save()
            return outcome
        } catch let error as ImportError {
            context.rollback()
            throw error
        } catch {
            context.rollback()
            throw ImportError(error.localizedDescription)
        }
    }

    public func importRecords() throws -> [ImportRecord] {
        try context.fetch(FetchDescriptor<ImportRecord>())
    }

    /// The last successful import, for Settings and the sidebar.
    public func lastImport() throws -> ImportRecord? {
        let imported = ImportStatus.imported.rawValue
        var descriptor = FetchDescriptor<ImportRecord>(
            predicate: #Predicate { $0.statusRaw == imported },
            sortBy: [SortDescriptor(\.finishedAt, order: .reverse)]
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func write(_ request: ImportRequest, photos: [[PreparedPhoto]], now: Date) throws -> ImportOutcome {
        var outcome = ImportOutcome()
        var nextNumber = try nextWineNumber()
        var bySignature: [String: Wine] = [:]
        var byNumber: [Int: Wine] = [:]
        for wine in try wines().sorted(by: { $0.number < $1.number }) {
            byNumber[wine.number] = wine
            if bySignature[wine.signature] == nil { bySignature[wine.signature] = wine }
        }
        var grapes = GrapeIndex(try self.grapes())
        // The photos each wine has so far, also those added by this import.
        var photoCounts: [Int: Int] = [:]

        for (index, item) in request.bottles.enumerated() {
            let wine: Wine
            var isNew = false
            if let number = item.wineNumber {
                guard let existing = byNumber[number] else {
                    throw ImportError(String(localized: "Bottle \(index + 1): wine \(number) isn’t in the cellar."))
                }
                wine = existing
            } else {
                guard let values = item.wine else {
                    throw ImportError(String(localized: "Bottle \(index + 1): “\("wine")” \(String(localized: "is missing."))"))
                }
                // Grapes first: canonical varieties and the synonyms learned from labels.
                let resolved = (values.grapes ?? []).map { entry in (grapes.resolve(entry, in: context), entry) }
                let signature = Signature.compute(Signature.Input(
                    producer: values.producer, vintage: values.vintage, appellation: values.appellation,
                    vineyard: values.vineyard, name: values.name, qualityLevel: values.qualityLevel,
                    wineType: values.wineType?.rawValue, grapes: resolved.map(\.0.grape.name)
                ))
                if let match = bySignature[signature] {
                    wine = match
                } else {
                    wine = Wine(number: nextNumber, producer: values.producer)
                    nextNumber += 1
                    context.insert(wine)
                    apply(values, to: wine, signature: signature, now: now)
                    for (position, (grape, entry)) in resolved.enumerated() {
                        let link = WineGrape()
                        link.position = position
                        link.labelName = grape.labelName
                        link.percentage = entry.percentage
                        context.insert(link)
                        link.wine = wine
                        link.grape = grape.grape
                    }
                    bySignature[signature] = wine
                    byNumber[wine.number] = wine
                    photoCounts[wine.number] = 0
                    isNew = true
                }
            }
            if isNew {
                outcome.newWineNumbers.append(wine.number)
            } else if !outcome.newWineNumbers.contains(wine.number), !outcome.matchedWineNumbers.contains(wine.number) {
                outcome.matchedWineNumbers.append(wine.number)
            }

            if let values = item.wine {
                outcome.keep(applyOwn(values, to: wine), of: wine.number)
            }

            let bottle = Bottle()
            context.insert(bottle)
            bottle.wine = wine
            apply(item.bottle, to: bottle, now: now)
            outcome.bottleCount += 1

            let count = photoCounts[wine.number] ?? (wine.photos?.count ?? 0)
            let own = index < photos.count ? photos[index] : []
            for (offset, prepared) in own.enumerated() {
                let photo = Photo(fileName: prepared.name)
                photo.imageData = prepared.image.image
                photo.thumbnailData = prepared.image.thumbnail
                photo.position = count + offset
                photo.isPrimary = count == 0 && offset == 0
                photo.createdAt = now
                context.insert(photo)
                photo.wine = wine
                outcome.photoCount += 1
            }
            photoCounts[wine.number] = count + own.count
            outcome.openQuestionCount += item.openQuestions?.count ?? 0
            wine.updatedAt = now
        }
        return outcome
    }

    private func apply(_ values: ImportWine, to wine: Wine, signature: String, now: Date) {
        wine.producer = values.producer
        wine.name = values.name
        wine.vintage = values.vintage
        wine.wineType = values.wineType
        wine.color = values.color
        wine.sweetness = values.sweetness
        wine.qualityLevel = values.qualityLevel
        wine.region = values.region
        wine.country = values.country
        wine.appellation = values.appellation
        wine.vineyard = values.vineyard
        wine.abv = values.abv
        wine.residualSugar = values.residualSugar
        wine.acidity = values.acidity
        wine.drinkFrom = values.drinkFrom
        wine.drinkUntil = values.drinkUntil
        wine.notes = values.description
        wine.foodPairing = values.foodPairing
        wine.servingTemp = values.servingTemp
        wine.closure = values.closure
        wine.isOrganic = values.isOrganic
        wine.isVegan = values.isVegan
        wine.externalLinksJSON = Self.json(values.externalLinks ?? [])
        wine.extraDataJSON = Self.json(values.extraData ?? [:])
        wine.dataSources = values.dataSources ?? [:]
        wine.importConfidence = values.importConfidence
        wine.signature = signature
        wine.createdAt = now
        wine.updatedAt = now
    }

    /// The rating and the user's notes, each only where the wine has none: an
    /// import cannot be undone. Returns those that stayed although the import
    /// had others.
    private func applyOwn(_ values: ImportWine, to wine: Wine) -> [String] {
        var kept: [String] = []
        if let rating = values.rating {
            if wine.rating == nil {
                wine.rating = rating
            } else if wine.rating != rating {
                kept.append("rating")
            }
        }
        let notes = values.userNotes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !notes.isEmpty {
            let existing = wine.userNotes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if existing.isEmpty {
                wine.userNotes = notes
                var sources = wine.dataSources
                sources[WineField.userNotes.rawValue] = .user
                wine.dataSources = sources
            } else if existing != notes {
                kept.append(WineField.userNotes.rawValue)
            }
        }
        return kept
    }

    private func apply(_ values: ImportBottleData, to bottle: Bottle, now: Date) {
        bottle.sizeML = values.sizeML ?? 750
        bottle.location = values.location
        bottle.purchaseDate = values.purchaseDate.flatMap { Day.parse(day: $0) }
        bottle.purchasePrice = values.purchasePrice
        bottle.vendor = values.vendor
        bottle.price = values.price
        bottle.status = values.status ?? .inStock
        bottle.drunkOn = values.drunkOn.flatMap { Day.parse(day: $0) }
        bottle.personalRating = values.personalRating
        bottle.createdAt = now
        bottle.updatedAt = now
    }

    static func json<T: Encodable>(_ value: T) -> String? {
        (try? JSONEncoder.sorted.encode(value)).flatMap { String(data: $0, encoding: .utf8) }
    }
}

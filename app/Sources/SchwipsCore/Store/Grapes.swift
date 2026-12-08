import Foundation
import SwiftData

/// Canonical grapes by name and synonyms by text, growing as a batch adds them.
/// Lookups ignore case and accents, so no second grape arises from a spelling.
@MainActor
struct GrapeIndex {
    private var byName: [String: Grape] = [:]
    private var bySynonym: [String: Grape] = [:]

    init(_ grapes: [Grape]) {
        for grape in grapes {
            let key = Signature.normalize(grape.name)
            byName[key] = byName[key] ?? grape
            for alias in grape.aliases ?? [] { bySynonym[Signature.normalize(alias.alias)] = grape }
        }
    }

    /// The grape of that name, or the one it is a synonym of.
    func find(_ name: String) -> Grape? {
        let key = Signature.normalize(name)
        return byName[key] ?? bySynonym[key]
    }

    /// The grape found for that name, else a new one.
    mutating func resolve(name: String, color: String?, in context: ModelContext) -> Grape {
        if let grape = find(name) { return grape }
        let key = Signature.normalize(name)
        let grape = Grape(name: name.trimmingCharacters(in: .whitespacesAndNewlines), colorRaw: color)
        context.insert(grape)
        byName[key] = grape
        return grape
    }

    mutating func learnSynonym(_ synonym: String, for grape: Grape, in context: ModelContext) {
        let key = Signature.normalize(synonym)
        guard !key.isEmpty, byName[key] == nil, bySynonym[key] == nil else { return }
        let entry = GrapeAlias(alias: synonym)
        context.insert(entry)
        entry.grape = grape
        bySynonym[key] = grape
    }

    /// The name to show for a wine's grape: the label name given, or a synonym
    /// that was given as the canonical name.
    static func labelName(of entry: GrapeEntry, for grape: Grape) -> String? {
        if let label = entry.labelName?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty { return label }
        return Signature.normalize(entry.canonical) == Signature.normalize(grape.name) ? nil : entry.canonical
    }

    /// A wine's grape as an agent gives it. A new name becomes a grape, and a
    /// label name that differs is remembered as its synonym.
    mutating func resolve(_ entry: GrapeEntry, in context: ModelContext) -> (grape: Grape, labelName: String?) {
        let grape = resolve(name: entry.canonical, color: entry.color?.rawValue, in: context)
        let label = Self.labelName(of: entry, for: grape)
        if let label { learnSynonym(label, for: grape, in: context) }
        return (grape, label)
    }
}

/// One grape of a wine, as an import or an edit names it.
public struct GrapeEntry: Decodable, Sendable, Equatable {
    public var canonical: String
    public var labelName: String?
    public var color: GrapeColor?
    public var percentage: Double?

    enum CodingKeys: String, CodingKey {
        case canonical, color, percentage
        case labelName = "label_name"
    }

    public init(canonical: String, labelName: String? = nil, color: GrapeColor? = nil, percentage: Double? = nil) {
        self.canonical = canonical
        self.labelName = labelName
        self.color = color
        self.percentage = percentage
    }
}

extension Cellar {
    /// Fills a new cellar's grape list with the common varieties and their
    /// synonyms, so "Pinot Grigio" resolves to Grauburgunder. A cellar that has
    /// wines or grapes is left alone.
    public func seedGrapesIfEmpty() throws {
        guard try isEmpty(), try context.fetchCount(FetchDescriptor<Grape>()) == 0 else { return }
        var index = GrapeIndex([])
        for seed in GrapeSeed.all {
            let grape = index.resolve(name: seed.name, color: seed.color, in: context)
            for synonym in seed.synonyms { index.learnSynonym(synonym, for: grape, in: context) }
        }
        try save()
    }
}

enum GrapeSeed {
    struct Entry {
        let name: String
        let color: String
        let synonyms: [String]
    }

    static let all: [Entry] = [
        Entry(name: "Grauburgunder", color: "white", synonyms: ["Pinot Gris", "Pinot Grigio", "Ruländer"]),
        Entry(name: "Weißburgunder", color: "white", synonyms: ["Pinot Blanc", "Pinot Bianco", "Klevner"]),
        Entry(name: "Spätburgunder", color: "red", synonyms: ["Pinot Noir", "Pinot Nero", "Blauburgunder"]),
        Entry(name: "Müller-Thurgau", color: "white", synonyms: ["Rivaner"]),
        Entry(name: "Zweigelt", color: "red", synonyms: ["Blauer Zweigelt"]),
        Entry(name: "Riesling", color: "white", synonyms: []),
        Entry(name: "Silvaner", color: "white", synonyms: []),
        Entry(name: "Chardonnay", color: "white", synonyms: []),
        Entry(name: "Sauvignon Blanc", color: "white", synonyms: []),
        Entry(name: "Nebbiolo", color: "red", synonyms: []),
        Entry(name: "Sangiovese", color: "red", synonyms: []),
        Entry(name: "Merlot", color: "red", synonyms: []),
        Entry(name: "Cabernet Sauvignon", color: "red", synonyms: []),
    ]
}

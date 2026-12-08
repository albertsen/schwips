import Foundation

/// Wines, bottles and grapes as agents receive them: the field names the tools
/// take, with the names of colours, types, statuses and sources in the app's
/// language. Wine data is never translated; a missing value is left out.
@MainActor
struct AgentEncoding {
    /// The year readiness is judged by.
    var year: Int

    /// A listed wine: what finding and pairing need.
    func summary(_ wine: Wine) -> JSONValue {
        .object(summaryFields(wine, grapes: .array(wine.canonicalGrapeNames.map(JSONValue.string))))
    }

    /// Every stored value of a wine.
    func full(_ wine: Wine) -> JSONValue {
        let grapes: [JSONValue] = wine.orderedGrapes.map { link in
            .fields([
                ("canonical", .text(link.grape?.name)), ("label_name", .text(link.labelName)),
                ("color", .text(link.grape?.color.map(Self.name))), ("percentage", .decimal(link.percentage)),
            ])
        }
        var fields = summaryFields(wine, grapes: .array(grapes))
        let rest = JSONValue.fields([
            ("abv", .decimal(wine.abv)),
            ("residual_sugar_gl", .decimal(wine.residualSugar)),
            ("acidity_gl", .decimal(wine.acidity)),
            ("serving_temp_c", .text(wine.servingTemp)),
            ("closure", .text(wine.closure?.label)),
            ("is_organic", wine.isOrganic.map(JSONValue.bool)),
            ("is_vegan", wine.isVegan.map(JSONValue.bool)),
            ("external_links", .array(wine.externalLinks.map(JSONValue.string))),
            ("extra_data", wine.extraDataJSON.flatMap { try? JSONValue.decode(Data($0.utf8)) }),
            ("sources", .object(wine.dataSources.mapValues { .string(Self.name($0)) })),
            ("import_confidence", .decimal(wine.importConfidence)),
            ("added", .string(Day.iso(wine.createdAt))),
            ("bottles", .array((wine.inStockBottles + wine.drunkBottles + wine.allBottles.filter { $0.status == .gifted }).map(bottle))),
            ("photos", .array(wine.orderedPhotos.map(photo))),
        ])
        fields.merge(rest.object ?? [:]) { first, _ in first }
        return .object(fields)
    }

    func bottle(_ bottle: Bottle) -> JSONValue {
        .fields([
            ("id", .string(bottle.id.uuidString)),
            ("status", .string(Self.name(bottle.status))),
            ("bottle_size_ml", .integer(bottle.sizeML)),
            ("location", .text(bottle.location)),
            ("purchase_date", .text(bottle.purchaseDate.map { Day.iso($0) })),
            ("purchase_price", .decimal(bottle.purchasePrice)),
            ("purchase_vendor", .text(bottle.vendor)),
            ("current_value", .decimal(bottle.price)),
            ("consumed_date", .text(bottle.drunkOn.map { Day.iso($0) })),
            ("personal_rating", .integer(bottle.personalRating)),
        ])
    }

    func photo(_ photo: Photo) -> JSONValue {
        .fields([
            ("id", .string(photo.id.uuidString)), ("file_name", .string(photo.fileName)),
            ("main", .bool(photo.isPrimary)),
        ])
    }

    func grape(_ grape: Grape) -> JSONValue {
        let wines = Set((grape.wineGrapes ?? []).compactMap { $0.wine?.number })
        return .fields([
            ("name", .string(grape.name)),
            ("color", .text(grape.color.map(Self.name))),
            ("synonyms", .array((grape.aliases ?? []).map(\.alias).sorted().map(JSONValue.string))),
            ("wines", .integer(wines.count)),
        ])
    }

    /// Number, link and name: what points the user to a wine.
    func reference(_ wine: Wine) -> JSONValue {
        .fields([("number", .integer(wine.number)), ("link", .string(wine.link)), ("name", .string(wine.fullName))])
    }

    private func summaryFields(_ wine: Wine, grapes: JSONValue) -> [String: JSONValue] {
        JSONValue.fields([
            ("number", .integer(wine.number)),
            ("link", .string(wine.link)),
            ("producer", .string(wine.producer)),
            ("name", .text(wine.name)),
            ("vintage", .integer(wine.vintage)),
            ("wine_type", .text(wine.wineType?.label)),
            ("color", .text(wine.color?.label)),
            ("sweetness", .text(wine.sweetness?.label)),
            ("grapes", grapes),
            ("quality_level", .text(wine.qualityLevel)),
            ("appellation", .text(wine.appellation)),
            ("vineyard", .text(wine.vineyard)),
            ("region", .text(wine.region)),
            ("country", .text(wine.country)),
            ("description", .text(wine.notes)),
            ("food_pairing", .text(wine.foodPairing)),
            ("user_notes", .text(wine.userNotes)),
            ("rating", .integer(wine.rating)),
            ("current_value", .decimal(wine.price)),
            ("drink_from", .integer(wine.drinkFrom)),
            ("drink_until", .integer(wine.drinkUntil)),
            ("ready_to_drink", .bool(wine.isReady(in: year))),
            ("bottles_in_stock", .integer(wine.inStockCount)),
        ]).object ?? [:]
    }

    // MARK: Names

    nonisolated static func name(_ status: BottleStatus) -> String {
        switch status {
        case .inStock: String(localized: "In stock")
        case .consumed: String(localized: "Drunk")
        case .gifted: String(localized: "Given away")
        }
    }

    nonisolated static func name(_ color: GrapeColor) -> String {
        (color == .white ? WineColor.white : WineColor.red).label
    }

    nonisolated static func name(_ source: Provenance) -> String {
        switch source {
        case .label: String(localized: "source.label", defaultValue: "Label")
        case .research: String(localized: "source.research", defaultValue: "Research")
        case .user: String(localized: "source.user", defaultValue: "User")
        }
    }
}

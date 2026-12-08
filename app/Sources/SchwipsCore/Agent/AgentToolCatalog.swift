import Foundation

/// One tool an agent can call, as MCP's `tools/list` describes it.
public struct AgentTool: Sendable, Equatable {
    public enum Kind: Sendable, Equatable {
        /// Changes nothing.
        case read
        /// Changes the cellar.
        case change
        /// Deletes something; the agent asks the user first.
        case destructive
    }

    public var name: String
    /// The action as Settings names it under "Last change".
    public var title: String
    public var description: String
    public var inputSchema: JSONValue
    public var kind: Kind

    public var json: JSONValue {
        .fields([
            ("name", .string(name)),
            ("title", .string(title)),
            ("description", .string(description)),
            ("inputSchema", inputSchema),
            ("annotations", .fields([
                ("title", .string(title)),
                ("readOnlyHint", .bool(kind == .read)),
                ("destructiveHint", .bool(kind == .destructive)),
                ("openWorldHint", .bool(false)),
            ])),
        ])
    }

    /// The arguments the schema names; a call with any other is refused.
    var argumentNames: Set<String> {
        Set((inputSchema["properties"]?.object ?? [:]).keys)
    }
}

/// Every tool, in a fixed order, with its texts in the app's language. The
/// helper lists them itself while the app is closed, so the list comes from the
/// same code on both sides. A feature that adds something the user can do in
/// the window adds its tool here and in `AgentTools`.
///
/// Inputs take the stored English identifiers; the descriptions pair each with
/// the name the window shows.
public struct AgentToolCatalog: Sendable {
    public var locale: Locale

    public init(locale: Locale = .current) {
        self.locale = locale
    }

    /// The `tools/list` result.
    public var listResult: JSONValue {
        .fields([("tools", .array(tools.map(\.json)))])
    }

    /// Whether a call may have changed the cellar: every tool that isn't known
    /// to only read.
    public func changesCellar(_ name: String?) -> Bool {
        tools.first { $0.name == name }?.kind != .read
    }

    // MARK: The tools

    public var tools: [AgentTool] {
        [
            // Reading
            tool("list_wines", "List Wines",
                 "Lists the wines of one of the window’s lists, narrowed by search words and filters and sorted, exactly as the window would show them. Each wine comes with what finding and pairing need, its number and its link. The window itself is not changed.",
                 .read, [
                    param("list", enumeration(Self.lists.map { ($0.id, $0.list.title) }, "Which list. Without it, in_stock.")),
                    param("search", string("Words to search for, like the search field.")),
                    param("color", enumeration(WineColor.allCases.map { ($0.rawValue, $0.label) }, "Only wines of this colour.")),
                    param("wine_type", enumeration(WineType.allCases.map { ($0.rawValue, $0.label) }, "Only wines of this type.")),
                    param("grape", string("Only wines with this canonical grape, as list_grapes names it.")),
                    param("country", string("Only wines of this country, as stored.")),
                    param("region", string("Only wines of this region, as stored.")),
                    param("producer", string("Only wines of this winery, as stored.")),
                    param("price", integer("Only wines in this ten-euro price step, given by its lower end: 20 means from 20 to under 30 euros.")),
                    param("rating", integer("Only wines with this rating, 1 to 5 stars.")),
                    param("sort", enumeration(Self.sortFields.map { ($0.id, $0.field.title) }, "The sort field. Without it, winery.")),
                    param("ascending", boolean("false reverses the order. Without it, true.")),
                 ]),
            tool("get_wine", "Show Wine",
                 "Gives every stored value of one wine: its facts with their sources, grapes, description, the user’s notes, rating, links, bottles with their history, and the ids of its photos.",
                 .read, [param("number", number, required: true)]),
            tool("get_photo", "Show Photo",
                 "Gives one label photo of a wine as an image.",
                 .read, [
                    param("number", number, required: true),
                    param("photo", string("The photo’s id, from get_wine. Without it, the main photo.")),
                 ]),
            tool("list_grapes", "List Grapes",
                 "Lists the cellar’s grapes with their synonyms and how many wines have each.",
                 .read, []),
            tool("get_import_guide", "Import Guide",
                 "Gives the rules for importing bottles, from label photos or from a list of wines such as a CellarTracker export, and for researching them. Call it before import_wines.",
                 .read, []),

            // Changing
            tool("import_wines", "Import Wines",
                 "Adds bottles, researched from label photos or taken from a list such as a CellarTracker export, all or nothing. A bottle goes to the wine named by wine_number, or to the wine it matches; otherwise a new wine is created. Read get_import_guide first. Photo files stay where they are.",
                 .change, [param("bottles", array(importBottle, "The bottles, one entry per physical bottle."), required: true)]),
            tool("update_wine", "Edit Wine",
                 "Changes the values given and leaves the others as they are; null removes a value. Saves all of them or none. Say in source where changed facts come from.",
                 .change, [
                    param("number", number, required: true),
                    param("source", enumeration(Self.sources, "Where the changed facts come from. Required when facts change; rating and user_notes need none.")),
                    param("rating", nullable("integer", "1 to 5 stars.")),
                    param("user_notes", nullable("string", "The user’s own notes.")),
                    param("current_value", nullable("number", "The price in euros; every bottle of the wine gets it.")),
                 ] + wineFields(forImport: false)),
            tool("add_bottle", "Add Bottle",
                 "Adds one 750 ml bottle in stock with the wine’s price.",
                 .change, [param("number", number, required: true)]),
            tool("mark_drunk", "Mark as Drunk",
                 "Marks a bottle in stock as drunk.",
                 .change, [
                    param("number", number, required: true),
                    param("bottle", string("The bottle’s id, from get_wine. Without it, the first bottle in stock.")),
                    param("date", string("The day, like 2026-11-23. Without it, today.")),
                 ]),
            tool("set_drunk_date", "Change Drunk Date",
                 "Changes the day a drunk bottle was drunk.",
                 .change, [
                    param("number", number, required: true),
                    param("bottle", bottleID, required: true),
                    param("date", string("The day, like 2026-11-23."), required: true),
                 ]),
            tool("set_bottle_location", "Edit Location",
                 "Sets where a bottle is.",
                 .change, [
                    param("number", number, required: true),
                    param("bottle", bottleID, required: true),
                    param("location", nullable("string", "Where the bottle is; null removes it."), required: true),
                 ]),
            tool("add_photos", "Add Photos",
                 "Adds label photos to a wine from image files on this Mac. The files stay where they are.",
                 .change, [
                    param("number", number, required: true),
                    param("photos", paths, required: true),
                 ]),

            // Deleting
            tool("delete_wine", "Delete Wine",
                 "Deletes a wine with its bottles, history and photos. Schwips can’t undo this: ask the user first.",
                 .destructive, [param("number", number, required: true)]),
            tool("remove_bottle", "Remove Bottle",
                 "Removes a bottle in stock that was added by mistake. For a bottle that was opened, use mark_drunk. Schwips can’t undo this: ask the user first.",
                 .destructive, [
                    param("number", number, required: true),
                    param("bottle", bottleID, required: true),
                 ]),
            tool("remove_photo", "Remove Photo",
                 "Removes one photo of a wine. Schwips can’t undo this: ask the user first.",
                 .destructive, [
                    param("number", number, required: true),
                    param("photo", string("The photo’s id, from get_wine."), required: true),
                 ]),
        ]
    }

    // MARK: Identifiers

    static let lists: [(id: String, list: CellarList)] = [
        ("in_stock", .inStock), ("ready_to_drink", .readyToDrink), ("drunk", .drunk), ("all", .all),
    ]

    static let sortFields: [(id: String, field: SortField)] = [
        ("winery", .winery), ("vintage", .vintage), ("price", .price), ("rating", .rating),
        ("drinking_window", .drinkingWindow), ("date_added", .dateAdded),
    ]

    private static var sources: [(String, String)] {
        [Provenance.label, .research, .user].map { ($0.rawValue, AgentEncoding.name($0)) }
    }

    // MARK: Shared parameters

    private var number: JSONValue { integer("The wine’s number.") }
    private var bottleID: JSONValue { string("The bottle’s id, from get_wine.") }
    private var paths: JSONValue {
        array(.fields([("type", .string("string"))]), "Full paths of image files on this Mac; a path may start with ~.")
    }

    /// The wine's facts, as `update_wine` and `import_wines` take them.
    private func wineFields(forImport: Bool) -> [Parameter] {
        func field(_ type: String, _ description: LocalizedStringResource) -> JSONValue {
            nullable(type, description)
        }
        func choice(_ values: [(String, String)], _ description: LocalizedStringResource) -> JSONValue {
            .fields([
                ("type", .array([.string("string"), .string("null")])),
                ("enum", .array(values.map { .string($0.0) } + [.null])),
                ("description", .string(paired(values, description))),
            ])
        }
        return [
            param("producer", string("The winery."), required: forImport),
            param("name", field("string", "The wine’s name, as printed.")),
            param("vintage", field("integer", "The year; null for a wine without vintage.")),
            param("wine_type", choice(WineType.allCases.map { ($0.rawValue, $0.label) }, "Type.")),
            param("color", choice(WineColor.allCases.map { ($0.rawValue, $0.label) }, "Colour.")),
            param("sweetness", choice(Sweetness.allCases.map { ($0.rawValue, $0.label) }, "Taste.")),
            param("closure", choice(Closure.allCases.map { ($0.rawValue, $0.label) }, "Closure.")),
            param("quality_level", field("string", "Only the bare legal tier, such as DOCG or VDP.Erste Lage.")),
            param("appellation", field("string", "The named designation, such as Brunello di Montalcino.")),
            param("region", field("string", "The region.")),
            param("country", field("string", "The country.")),
            param("vineyard", field("string", "The vineyard.")),
            param("abv", field("number", "Alcohol by volume, in percent.")),
            param("residual_sugar_gl", field("number", "Residual sugar in grams per litre.")),
            param("acidity_gl", field("number", "Acidity in grams per litre.")),
            param("drink_from", field("integer", "First year of the drinking window.")),
            param("drink_until", field("integer", "Last year of the drinking window.")),
            param("serving_temp_c", field("string", "Serving temperature in °C, such as 10-12.")),
            param("food_pairing", field("string", "Dishes the wine goes with.")),
            param("description", field("string", "The description of the wine.")),
            param("is_organic", field("boolean", "Whether the wine is organic.")),
            param("is_vegan", field("boolean", "Whether the wine is vegan.")),
            param("external_links", array(.fields([("type", .string("string"))]), "Web addresses about the wine. Replaces them all.")),
            param("grapes", array(grape, "The grapes in label order. Replaces them all.")),
        ]
    }

    private var grape: JSONValue {
        let colors = GrapeColor.allCases.map { ($0.rawValue, AgentEncoding.name($0)) }
        return object([
            param("canonical", string("The canonical grape name, German-preferred, such as Grauburgunder."), required: true),
            param("label_name", nullable("string", "The name as printed, such as Pinot Grigio.")),
            param("color", enumeration(colors, "The grape’s colour.")),
            param("percentage", nullable("number", "Its share of the wine, 0 to 100.")),
        ])
    }

    private var importBottle: JSONValue {
        let importWine = object(wineFields(forImport: true) + [
            param("extra_data", .fields([
                ("type", .string("object")),
                ("description", textValue("Everything else printed on the label, such as barrel ageing or the bottle number.")),
            ])),
            param("data_sources", .fields([
                ("type", .string("object")),
                ("description", .string(paired(Self.sources, "For each field, where its value came from."))),
            ])),
            param("import_confidence", self.decimal("How sure you are of the wine’s data, 0 to 1."), required: true),
            param("rating", nullable("integer", "The user’s rating, 1 to 5 stars. A wine that has one keeps it.")),
            param("user_notes", nullable("string", "The user’s own notes. A wine that has some keeps them.")),
        ])
        let statuses = BottleStatus.allCases.map { ($0.rawValue, AgentEncoding.name($0)) }
        let bottleData = object([
            param("bottle_size_ml", integer("The size in millilitres. Without it, 750.")),
            param("current_value", nullable("number", "The current retail price in euros.")),
            param("purchase_price", nullable("number", "What the user paid, only if they say so.")),
            param("purchase_date", nullable("string", "The day, like 2026-11-23.")),
            param("purchase_vendor", nullable("string", "Where it was bought.")),
            param("location", nullable("string", "Where the bottle is.")),
            param("status", enumeration(statuses, "Without it, in_stock.")),
            param("consumed_date", nullable("string", "The day, like 2026-11-23.")),
            param("personal_rating", nullable("integer", "1 to 5 stars.")),
        ])
        return object([
            param("photos", paths),
            param("wine_number", integer("Adds the bottle to this wine of the cellar; wine may then be left out.")),
            param("wine", importWine),
            param("bottle", bottleData, required: true),
            param("open_questions", array(.fields([("type", .string("string"))]), "What stayed unclear, for the user.")),
        ])
    }

    // MARK: Schema building

    private struct Parameter {
        var name: String
        var schema: JSONValue
        var required: Bool
    }

    private func param(_ name: String, _ schema: JSONValue, required: Bool = false) -> Parameter {
        Parameter(name: name, schema: schema, required: required)
    }

    private func tool(
        _ name: String, _ title: LocalizedStringResource, _ description: LocalizedStringResource,
        _ kind: AgentTool.Kind, _ parameters: [Parameter]
    ) -> AgentTool {
        AgentTool(name: name, title: text(title), description: text(description), inputSchema: object(parameters), kind: kind)
    }

    private func object(_ parameters: [Parameter]) -> JSONValue {
        var properties: [String: JSONValue] = [:]
        for parameter in parameters { properties[parameter.name] = parameter.schema }
        let required = parameters.filter(\.required).map { JSONValue.string($0.name) }
        return .fields([
            ("type", .string("object")),
            ("properties", .object(properties)),
            ("required", required.isEmpty ? nil : .array(required)),
        ])
    }

    private func text(_ resource: LocalizedStringResource) -> String {
        var resource = resource
        resource.locale = locale
        return String(localized: resource)
    }

    private func textValue(_ resource: LocalizedStringResource) -> JSONValue {
        .string(text(resource))
    }

    /// "Only wines of this colour. white = White, red = Red".
    private func paired(_ values: [(String, String)], _ description: LocalizedStringResource) -> String {
        "\(text(description)) \(values.map { "\($0.0) = \($0.1)" }.joined(separator: ", "))"
    }

    private func typed(_ type: String, _ description: LocalizedStringResource) -> JSONValue {
        .fields([("type", .string(type)), ("description", textValue(description))])
    }

    private func string(_ description: LocalizedStringResource) -> JSONValue { typed("string", description) }
    private func integer(_ description: LocalizedStringResource) -> JSONValue { typed("integer", description) }
    private func decimal(_ description: LocalizedStringResource) -> JSONValue { typed("number", description) }
    private func boolean(_ description: LocalizedStringResource) -> JSONValue { typed("boolean", description) }

    private func nullable(_ type: String, _ description: LocalizedStringResource) -> JSONValue {
        .fields([("type", .array([.string(type), .string("null")])), ("description", textValue(description))])
    }

    private func enumeration(_ values: [(String, String)], _ description: LocalizedStringResource) -> JSONValue {
        .fields([
            ("type", .string("string")),
            ("enum", .array(values.map { .string($0.0) })),
            ("description", .string(paired(values, description))),
        ])
    }

    private func array(_ items: JSONValue, _ description: LocalizedStringResource) -> JSONValue {
        .fields([("type", .string("array")), ("items", items), ("description", textValue(description))])
    }
}

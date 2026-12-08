import Foundation

/// The rules for reading and researching wines before an import, which
/// `get_import_guide` returns: every agent gets them from the server alone.
/// The allowed values come from the enums, so they cannot drift.
public struct ImportGuide: Sendable {
    public var locale: Locale

    public init(locale: Locale = .current) {
        self.locale = locale
    }

    public var text: String {
        [grouping, reading, values, designations, grapes, research, sources, matching, importing].joined(separator: "\n\n")
    }

    private var grouping: String {
        String(localized: "guide.grouping", defaultValue: """
        Grouping photos into bottles
        Group by file name order first (consecutive numbers usually show the same bottle), then confirm by looking. Front label, back label, capsule and any number of overlapping or turned shots of one label belong together; a group has no fixed size. If a photo’s bottle is truly ambiguous, say so in open_questions instead of guessing.
        """, locale: locale)
    }

    private var reading: String {
        String(localized: "guide.reading", defaultValue: """
        Reading the labels
        Labels may be in any language; read them whatever the language. Store free text from the label (producer, region, vineyard, name, a printed description) as printed. What you write yourself (a researched description, food_pairing, open_questions) is in English. Normalize wine_type, color, sweetness and closure to the allowed values below.
        """, locale: locale)
    }

    private var values: String {
        let lines = [
            Self.line("wine_type", WineType.allCases.map { ($0.rawValue, $0.label) }),
            Self.line("color", WineColor.allCases.map { ($0.rawValue, $0.label) }),
            Self.line("sweetness", Sweetness.allCases.map { ($0.rawValue, $0.label) }),
            Self.line("closure", Closure.allCases.map { ($0.rawValue, $0.label) }),
        ].joined(separator: "\n")
        return String(localized: "guide.values", defaultValue: """
        Allowed values
        \(lines)
        wine_type is a coarse category, checked in this order: kabinett (the German Prädikat “Kabinett” is on the label), then champagne (the appellation is Champagne), then sparkling (any other Sekt, Crémant, Spumante, Cava …), else wine (still). Finer designations (GG, Lagenwein, “Rotwein trocken” …) go into quality_level, description or extra_data.
        """, locale: locale)
    }

    private var designations: String {
        String(localized: "guide.designations", defaultValue: """
        Quality level and appellation
        quality_level holds only the bare legal tier (DOCG, VDP.Erste Lage); appellation the named designation (Brunello di Montalcino, Saint-Estèphe). Never combine or repeat them.
        """, locale: locale)
    }

    private var grapes: String {
        String(localized: "guide.grapes", defaultValue: """
        Grapes
        Resolve every printed grape to its canonical variety, German-preferred: printed “Pinot Grigio” becomes canonical “Grauburgunder” with label_name “Pinot Grigio”. Set color. Call list_grapes for the grapes and synonyms the cellar knows, and never invent a duplicate. An unknown variety becomes a new canonical grape, or an open question.
        If the label names a designation instead of grapes (Chianti, Bordeaux, Rioja, Châteauneuf-du-Pape …), set appellation (source label), research the typical or legal blend (Chianti is mostly Sangiovese), enter those grapes with typical percentages and no label_name, mark grapes as research and add an open question that they were derived from the appellation, not read from the label.
        """, locale: locale)
    }

    private var research: String {
        String(localized: "guide.research", defaultValue: """
        Research
        Search the web for what the label doesn’t say: drinking window, blend, critic ratings, facts about the region.
        Price: look up the current retail price (the producer’s shop, a specialist dealer) of exactly this wine and vintage and give it as bottle.current_value. purchase_price stays empty unless the user says what they paid. Without a reliable price leave current_value empty and add an open question.
        Put everything printed that has no field of its own into extra_data (barrel ageing, hand harvest, bottle number, awards …).
        """, locale: locale)
    }

    private var sources: String {
        String(localized: "guide.sources", defaultValue: """
        Sources and doubt
        Record in data_sources for each field whether it came from the label or from research, and give import_confidence from 0 to 1.
        Guess nothing. If a field is unreadable or missing, try research first; if it stays unclear, leave it empty, lower import_confidence and add a note to the bottle’s open_questions (such as “Vintage on the capsule unreadable: 2019 or 2021?”). You may ask the user; whatever stays unresolved goes into open_questions.
        """, locale: locale)
    }

    private var matching: String {
        String(localized: "guide.matching", defaultValue: """
        Wines already in the cellar
        Schwips adds a bottle to a wine with the same producer, vintage, appellation, vineyard, name, quality level, type and grapes. It cannot see that two spellings mean one wine, so search with list_wines (list all) for the same wine written differently. To add a bottle to a particular wine, give its wine_number and leave wine out.
        """, locale: locale)
    }

    private var importing: String {
        String(localized: "guide.importing", defaultValue: """
        Importing
        Call import_wines with one entry per physical bottle; no separate approval is needed. Give each photo as the full path of an image file on this Mac; Schwips never moves or changes the files. The import is all or nothing: on an error, fix the named problem and call again. If a call ends without an answer, check with list_wines before you try again, or the bottles are added twice. Afterwards tell the user what was imported, with each wine’s link, the open questions and the values you are unsure of.
        """, locale: locale)
    }

    private static func line(_ key: String, _ values: [(String, String)]) -> String {
        "\(key): \(values.map { "\($0.0) = \($0.1)" }.joined(separator: ", "))"
    }
}

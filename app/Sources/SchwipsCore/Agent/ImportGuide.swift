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
        [grouping, reading, values, designations, grapes, research, sources, matching, importing, list].joined(separator: "\n\n")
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

    /// For lists such as a CellarTracker export. Values are described by what
    /// they mean, not by a service's column names.
    private var list: String {
        String(localized: "guide.list", defaultValue: """
        Importing a list of wines
        These rules are for a list instead of label photos, such as a CellarTracker export (files with the bottles in stock, the consumed bottles and the tasting notes, which belong together by the list’s own wine identifier). Where they differ from the rules above about prices, sources and research, they apply. Read the files completely; if umlauts or accents come out broken, read them as Windows-1252.
        Before importing, ask the user two things. First: compare the list with list_wines (list all), name the wines that are already in the cellar and ask whether those are the same bottles or additional ones. Don’t import the same bottles again; offer to add their rating and notes with update_wine where the wine has none. Second: whether to research what the list lacks or to take it as it is.
        One entry per physical bottle: status in_stock, consumed with the day it was drunk as consumed_date, or gifted for one given away. Leave out pending purchases and bottles that left the cellar another way (sold, broken, lost …) and tell the user which.
        Values from the list are the user’s: mark them user in data_sources, and what you research research. import_confidence says how sure you are that you read the list right. Add no photos. Give days like 2026-11-23, whatever the list’s format. What was paid goes into purchase_price; fill current_value only from a current value the list names or from research the user asked for. Prices are in euros: if the list’s are in another currency, ask before converting them. Placeholder years such as 1001 (no vintage) or 9999 mean no value.
        Scores and notes go in wine: rating and user_notes. Turn a 100-point score into stars: 95–100 = 5, 90–94 = 4, 85–89 = 3, 80–84 = 2, below 80 = 1; with several scores, take the newest. Put all the tasting notes of a wine into user_notes, newest first, each with its day and original score.
        Send a large list in several calls of about 20 wines, each wine with all its bottles in one call. For a bottle with wine_number, give wine as well if there is a rating or notes (producer, import_confidence, rating, user_notes). The answer’s kept names wines that already had another rating or notes and kept them: ask the user before you change one with update_wine.
        """, locale: locale)
    }

    private static func line(_ key: String, _ values: [(String, String)]) -> String {
        "\(key): \(values.map { "\($0.0) = \($0.1)" }.joined(separator: ", "))"
    }
}

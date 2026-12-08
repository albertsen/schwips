import Foundation

/// What `import_wines` brings: bottles, each with the wine's data, the bottle's
/// data and label photos. The helper has replaced each photo path with the
/// file's name and bytes.
public struct ImportRequest: Decodable, Sendable {
    public var bottles: [ImportBottle]
}

public struct ImportBottle: Decodable, Sendable {
    public var photos: [ImportPhoto]?
    /// Adds the bottle to this wine; `wine` may then be left out.
    public var wineNumber: Int?
    public var wine: ImportWine?
    public var bottle: ImportBottleData
    public var openQuestions: [String]?

    enum CodingKeys: String, CodingKey {
        case photos, wine, bottle
        case wineNumber = "wine_number"
        case openQuestions = "open_questions"
    }
}

/// A photo as the app receives it: the file's name and its bytes.
public struct ImportPhoto: Decodable, Sendable {
    public var name: String
    public var data: Data
}

public struct ImportWine: Decodable, Sendable {
    public var producer: String
    public var name: String?
    public var vintage: Int?
    public var wineType: WineType?
    public var color: WineColor?
    public var sweetness: Sweetness?
    public var qualityLevel: String?
    public var region: String?
    public var country: String?
    public var appellation: String?
    public var vineyard: String?
    public var abv: Double?
    public var residualSugar: Double?
    public var acidity: Double?
    public var drinkFrom: Int?
    public var drinkUntil: Int?
    public var description: String?
    public var foodPairing: String?
    public var servingTemp: String?
    public var closure: Closure?
    public var isOrganic: Bool?
    public var isVegan: Bool?
    public var externalLinks: [String]?
    public var extraData: [String: JSONValue]?
    public var dataSources: [String: Provenance]?
    public var importConfidence: Double
    public var grapes: [GrapeEntry]?
    /// 1 to 5 stars and the user's own notes. Unlike the facts above, they also
    /// reach a wine that exists, where it has none (`Cellar.importBottles`).
    public var rating: Int?
    public var userNotes: String?

    enum CodingKeys: String, CodingKey {
        case producer, name, vintage, color, sweetness, region, country, appellation, vineyard, abv, closure, description, grapes
        case rating
        case userNotes = "user_notes"
        case wineType = "wine_type"
        case qualityLevel = "quality_level"
        case residualSugar = "residual_sugar_gl"
        case acidity = "acidity_gl"
        case drinkFrom = "drink_from"
        case drinkUntil = "drink_until"
        case foodPairing = "food_pairing"
        case servingTemp = "serving_temp_c"
        case isOrganic = "is_organic"
        case isVegan = "is_vegan"
        case externalLinks = "external_links"
        case extraData = "extra_data"
        case dataSources = "data_sources"
        case importConfidence = "import_confidence"
    }
}

public struct ImportBottleData: Decodable, Sendable {
    public var sizeML: Int?
    public var location: String?
    public var purchaseDate: String?
    public var purchasePrice: Double?
    public var vendor: String?
    public var price: Double?
    public var status: BottleStatus?
    public var drunkOn: String?
    public var personalRating: Int?

    enum CodingKeys: String, CodingKey {
        case location, status
        case sizeML = "bottle_size_ml"
        case purchaseDate = "purchase_date"
        case purchasePrice = "purchase_price"
        case vendor = "purchase_vendor"
        case price = "current_value"
        case drunkOn = "consumed_date"
        case personalRating = "personal_rating"
    }
}

/// An import the cellar refuses. The message names the first problem in the
/// app's language ("Bottle 2: “vintage” must be a whole number.").
public struct ImportError: LocalizedError, Equatable, Sendable {
    public let message: String
    public var errorDescription: String? { message }

    public init(_ message: String) {
        self.message = message
    }
}

extension ImportRequest {
    /// Decodes and checks the arguments of `import_wines`. Wine numbers and
    /// photos are checked by the importer.
    public static func decode(_ arguments: JSONValue) throws(ImportError) -> ImportRequest {
        let request: ImportRequest
        do {
            request = try JSONDecoder().decode(ImportRequest.self, from: arguments.encodedData())
        } catch let error as DecodingError {
            throw ImportError(DecodingMessage.text(for: error))
        } catch {
            throw ImportError(error.localizedDescription)
        }
        try request.check()
        return request
    }

    private func check() throws(ImportError) {
        guard !bottles.isEmpty else {
            throw ImportError(String(localized: "“\("bottles")” \(String(localized: "must not be empty."))"))
        }
        for (index, item) in bottles.enumerated() {
            let number = index + 1
            func fail(_ key: String, _ rule: String) -> ImportError {
                ImportError(String(localized: "Bottle \(number): “\(key)” \(rule)"))
            }
            if let wine = item.wine {
                if wine.producer.trimmingCharacters(in: .whitespaces).isEmpty {
                    throw fail("producer", String(localized: "must not be empty."))
                }
                if !(0...1).contains(wine.importConfidence) {
                    throw fail("import_confidence", String(localized: "must be between 0 and 1."))
                }
                if let rating = wine.rating, !(1...5).contains(rating) {
                    throw fail("rating", String(localized: "must be between 1 and 5."))
                }
                for grape in wine.grapes ?? [] where grape.canonical.trimmingCharacters(in: .whitespaces).isEmpty {
                    throw fail("canonical", String(localized: "must not be empty."))
                }
            } else if item.wineNumber == nil {
                throw fail("wine", String(localized: "is missing."))
            }
            if let rating = item.bottle.personalRating, !(1...5).contains(rating) {
                throw fail("personal_rating", String(localized: "must be between 1 and 5."))
            }
            for (key, day) in [("purchase_date", item.bottle.purchaseDate), ("consumed_date", item.bottle.drunkOn)] {
                if let day, Day.parse(day: day) == nil {
                    throw fail(key, String(localized: "has a value that isn’t allowed."))
                }
            }
        }
    }
}

/// "Bottle 2: “vintage” must be a whole number." from a decoding error's path.
enum DecodingMessage {
    static func text(for error: DecodingError) -> String {
        let path: [any CodingKey]
        let rule: String
        switch error {
        case .typeMismatch(let type, let context):
            path = context.codingPath
            rule = typeRule(type)
        case .valueNotFound(let type, let context):
            path = context.codingPath
            rule = type == String.self
                ? String(localized: "must not be empty.")
                : typeRule(type)
        case .keyNotFound(let key, let context):
            path = context.codingPath + [key]
            rule = String(localized: "is missing.")
        case .dataCorrupted(let context):
            path = context.codingPath
            rule = String(localized: "has a value that isn’t allowed.")
        @unknown default:
            return error.localizedDescription
        }
        let key = path.last { $0.intValue == nil }?.stringValue ?? "?"
        if path.first?.stringValue == "bottles", path.count > 1, let index = path[1].intValue {
            return String(localized: "Bottle \(index + 1): “\(key)” \(rule)")
        }
        return String(localized: "“\(key)” \(rule)")
    }

    private static func typeRule(_ type: Any.Type) -> String {
        if type == Int.self { return String(localized: "must be a whole number.") }
        if type == Double.self { return String(localized: "must be a number.") }
        if type == Bool.self { return String(localized: "must be true or false.") }
        if type == String.self { return String(localized: "must be text.") }
        if String(describing: type).hasPrefix("Array") { return String(localized: "must be a list.") }
        return String(localized: "has the wrong type.")
    }
}

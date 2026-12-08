import Foundation

/// A tool call's arguments, read with the messages the import uses
/// ("“number” is missing.").
struct AgentArguments {
    let values: [String: JSONValue]

    var json: JSONValue { .object(values) }

    func has(_ key: String) -> Bool { values[key] != nil }

    /// Nil when the key is missing or null.
    private func value(_ key: String) -> JSONValue? {
        guard let value = values[key], !value.isNull else { return nil }
        return value
    }

    func string(_ key: String) throws -> String? {
        guard let value = value(key) else { return nil }
        guard let text = value.string else { throw Self.error(key, String(localized: "must be text.")) }
        return text
    }

    func int(_ key: String) throws -> Int? {
        guard let value = value(key) else { return nil }
        guard let number = value.int else { throw Self.error(key, String(localized: "must be a whole number.")) }
        return number
    }

    func number(_ key: String) throws -> Double? {
        guard let value = value(key) else { return nil }
        guard let number = value.number else { throw Self.error(key, String(localized: "must be a number.")) }
        return number
    }

    func bool(_ key: String) throws -> Bool? {
        guard let value = value(key) else { return nil }
        guard let flag = value.bool else { throw Self.error(key, String(localized: "must be true or false.")) }
        return flag
    }

    func list(_ key: String) throws -> [JSONValue]? {
        guard let value = value(key) else { return nil }
        guard let list = value.array else { throw Self.error(key, String(localized: "must be a list.")) }
        return list
    }

    func requiredInt(_ key: String) throws -> Int {
        guard let number = try int(key) else { throw Self.error(key, String(localized: "is missing.")) }
        return number
    }

    func requiredString(_ key: String) throws -> String {
        guard let text = try string(key) else { throw Self.error(key, String(localized: "is missing.")) }
        return text
    }

    /// A stored identifier such as a colour's "red".
    func choice<T: RawRepresentable>(_ key: String, _ type: T.Type) throws -> T? where T.RawValue == String {
        guard let raw = try string(key) else { return nil }
        guard let choice = T(rawValue: raw) else { throw Self.notAllowed(key) }
        return choice
    }

    /// A value as it would be typed into the window's field: "" for null.
    func typed(_ key: String) throws -> String? {
        guard let value = values[key] else { return nil }
        switch value {
        case .null: return ""
        case .string(let text): return text
        case .number(let number):
            return number.rounded() == number && abs(number) < 1e15 ? String(Int(number)) : String(number)
        default: throw Self.error(key, String(localized: "has the wrong type."))
        }
    }

    static func error(_ key: String, _ rule: String) -> FieldError {
        FieldError(String(localized: "“\(key)” \(rule)"))
    }

    static func notAllowed(_ key: String) -> FieldError {
        error(key, String(localized: "has a value that isn’t allowed."))
    }
}

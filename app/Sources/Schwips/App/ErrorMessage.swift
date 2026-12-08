import Foundation

extension Error {
    /// The message to show: a `LocalizedError`'s description, else the system's.
    var message: String {
        (self as? LocalizedError)?.errorDescription ?? localizedDescription
    }
}

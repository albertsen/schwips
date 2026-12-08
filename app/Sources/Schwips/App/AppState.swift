import Foundation
import Observation
import SwiftData
import SchwipsCore

/// What the banner above the wine list shows.
enum Banner: Equatable {
    case importing(bottles: Int, photos: Int)
    case imported(ImportedBanner)
}

struct ImportedBanner: Equatable {
    var text: String
    var newWineNumbers: [Int]
}

/// The app's shared state: the store, the banner and requests to show a wine
/// (from a link or Show New Wines).
@MainActor
@Observable
final class AppState {
    let container: ModelContainer

    var banner: Banner?
    /// Wines an import created during this run, marked NEW.
    var newWineNumbers: Set<Int> = []
    /// A wine to select: switches to All Wines and clears filters and search.
    var requestedWine: Int?
    /// A link to a number the cellar doesn't have.
    var unknownWineNumber: Int?

    @ObservationIgnored private var runningImports = 0
    /// The banner to return to when an import fails.
    @ObservationIgnored private var bannerBeforeImport: Banner?

    init(container: ModelContainer) {
        self.container = container
        do {
            try Cellar(context: container.mainContext).seedGrapesIfEmpty()
        } catch {
            FileHandle.standardError.write(Data("grapes: \(error)\n".utf8))
        }
    }

    var cellar: Cellar { Cellar(context: container.mainContext) }

    // MARK: Imports

    /// Follows an agent's import in the banner. A failure shows nothing: the
    /// agent gets the message.
    func follow(_ event: AgentImportEvent) {
        switch event {
        case .started(let bottles, let photos):
            if runningImports == 0 { bannerBeforeImport = banner }
            runningImports += 1
            banner = .importing(bottles: bottles, photos: photos)
        case .finished(let outcome):
            runningImports -= 1
            newWineNumbers.formUnion(outcome.newWineNumbers)
            banner = .imported(ImportedBanner(
                text: ImportText.summary(outcome, cellar: cellar), newWineNumbers: outcome.newWineNumbers
            ))
            bannerBeforeImport = banner
        case .failed:
            runningImports -= 1
            if runningImports == 0, case .importing = banner { banner = bannerBeforeImport }
        }
    }

    // MARK: Links

    /// `schwips://wine/38`.
    func open(_ url: URL) {
        guard url.scheme == "schwips", url.host() == "wine", let number = Int(url.lastPathComponent) else { return }
        show(wine: number)
    }

    func show(wine number: Int) {
        if (try? cellar.wine(number: number)) == nil {
            unknownWineNumber = number
        } else {
            requestedWine = number
        }
    }
}

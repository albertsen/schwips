import SwiftUI
import SchwipsCore

/// No wines at all: how bottles arrive.
struct EmptyCellarView: View {
    @Environment(\.agentsLine) private var line

    var body: some View {
        ContentUnavailableView {
            Label {
                Text("Your cellar is empty").font(.system(.title2, design: .serif)).fontWeight(.semibold)
            } icon: {
                Image(systemName: "wineglass").foregroundStyle(Theme.accent)
            }
        } description: {
            Text("Switch on the MCP server, connect your agent and ask it to import your label photos. New bottles appear here by themselves.")
        } actions: {
            Button("Set Up Your Agent…") { line.openSetup() }
        }
    }
}

/// Nothing matches the search or filters.
struct NoMatchesView: View {
    let model: WindowModel

    var body: some View {
        ContentUnavailableView {
            if model.search.isEmpty {
                Text("No wines match these filters")
            } else {
                Text("No wines match “\(model.search)”")
            }
        } description: {
            if !model.filters.isEmpty {
                Text("with the filters \(Self.filterList(model.filters)).")
            }
        } actions: {
            Button("Reset Filters and Search") { model.resetFiltersAndSearch() }
        }
    }

    /// "Colour: Red, Winery: Diel" in the sidebar's order.
    @MainActor
    static func filterList(_ filters: CellarFilters) -> String {
        FilterFacet.allCases.compactMap { facet in
            guard let value = filters[facet] else { return nil }
            let shown: String = switch facet {
            case .color: WineColor(rawValue: value)?.label ?? value
            case .wineType: WineType(rawValue: value)?.label ?? value
            case .price: "\(value)–\((Int(value) ?? 0) + 10) €"
            case .rating: String(repeating: "★", count: Int(value) ?? 0)
            default: value
            }
            return "\(facet.title): \(shown)"
        }
        .joined(separator: ", ")
    }
}

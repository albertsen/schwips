import SwiftUI
import SchwipsCore

/// Importing, or what was imported, above the list.
struct ImportBannerView: View {
    let banner: Banner
    let model: WindowModel
    @Environment(AppState.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                switch banner {
                case .importing(let bottles, let photos):
                    ProgressView().controlSize(.small)
                    text(Text("Importing: \(WineText.bottles(bottles)), \(String(localized: "\(photos) photos"))"))
                    Spacer(minLength: 0)
                case .imported(let info):
                    Image(systemName: "checkmark.circle").foregroundStyle(Theme.success)
                    text(Text(verbatim: info.text))
                    Spacer(minLength: 0)
                    Button {
                        app.banner = nil
                    } label: {
                        Image(systemName: "xmark").font(.caption)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(Text("Close"))
                }
            }
            if case .imported(let info) = banner, let first = info.newWineNumbers.first {
                Button("Show New Wines") { model.reveal(first) }
                    .controlSize(.small)
                    .padding(.leading, 24)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(background))
    }

    private func text(_ text: Text) -> some View {
        text.font(.callout).fixedSize(horizontal: false, vertical: true)
    }

    private var background: Color {
        switch banner {
        case .importing: Color.primary.opacity(0.06)
        case .imported: Theme.ready.0
        }
    }
}

/// The banner's sentence for an import.
enum ImportText {
    @MainActor
    static func summary(_ outcome: ImportOutcome, cellar: Cellar) -> String {
        var parts: [String] = []
        if !outcome.newWineNumbers.isEmpty {
            parts.append(String(localized: "\(outcome.newWineNumbers.count) new wines"))
        }
        let matched = outcome.bottleCount - outcome.newWineNumbers.count
        let matchedWines = Set(outcome.matchedWineNumbers)
        if matched > 0 {
            if matchedWines.count == 1, let number = matchedWines.first, let wine = try? cellar.wine(number: number) {
                parts.append(String(localized: "\(matched) more bottles of \(wine.fullName)"))
            } else {
                parts.append(String(localized: "\(matched) more bottles of wines you have"))
            }
        }
        var text = String(localized: "Imported \(outcome.bottleCount) bottles: \(parts.formatted(.list(type: .and))).")
        if outcome.openQuestionCount > 0 {
            text += " " + String(localized: "\(outcome.openQuestionCount) open questions.")
        }
        return text
    }
}

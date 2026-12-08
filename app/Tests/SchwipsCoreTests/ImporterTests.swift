import Foundation
import SwiftData
import Testing
@testable import SchwipsCore

@MainActor
struct ImporterTests {
    private func request(_ bottles: [String]) throws -> ImportRequest {
        try ImportRequest.decode(JSONValue.decode(Data(#"{"bottles":[\#(bottles.joined(separator: ","))]}"#.utf8)))
    }

    private func bottle(producer: String = "Diel", name: String = "Eierfels", photos: [String] = [],
                        number: Int? = nil, grapes: String = #"[{"canonical":"Riesling","color":"white"}]"#) -> String {
        let data = makeJPEG(width: 30, height: 40).base64EncodedString()
        let photoList = photos.map { #"{"name":"\#($0)","data":"\#(data)"}"# }.joined(separator: ",")
        let target = number.map { #""wine_number":\#($0),"# } ?? ""
        return #"""
        {"photos":[\#(photoList)],\#(target)"open_questions":["Jahrgang?"],
         "wine":{"producer":"\#(producer)","name":"\#(name)","vintage":2023,"wine_type":"wine","color":"white",
                 "import_confidence":0.9,"data_sources":{"producer":"label"},"grapes":\#(grapes)},
         "bottle":{"current_value":26.0}}
        """#
    }

    private func importing(_ request: ImportRequest, into cellar: Cellar) async throws -> ImportOutcome {
        let photos = try await CellarImporter.prepare(request.bottles.map { $0.photos ?? [] })
        return try cellar.importBottles(request, photos: photos)
    }

    @Test func newWinesGetTheNextNumbersAndSecondBottleMatchesBySignature() async throws {
        let cellar = try makeCellar()
        try addWine(cellar, number: 41, producer: "Korrell")
        let request = try request([
            bottle(photos: ["A.jpeg", "B.jpeg"]), bottle(photos: ["C.jpeg"]), bottle(producer: "Bamberger", name: "Réserve"),
        ])
        let outcome = try await importing(request, into: cellar)

        #expect(outcome.newWineNumbers == [42, 43])
        #expect(outcome.matchedWineNumbers.isEmpty)
        #expect(outcome.bottleCount == 3)
        #expect(outcome.photoCount == 3)
        #expect(outcome.openQuestionCount == 3)
        let diel = try #require(try cellar.wine(number: 42))
        #expect(diel.inStockCount == 2)
        #expect(diel.price == 26)
        #expect(diel.orderedPhotos.map(\.fileName) == ["A.jpeg", "B.jpeg", "C.jpeg"])
        #expect(diel.orderedPhotos.map(\.isPrimary) == [true, false, false])
        #expect(diel.orderedPhotos.first?.thumbnailData != nil)
        #expect(diel.dataSources["producer"] == .label)
        let record = try #require(try cellar.lastImport())
        #expect(record.fileName.hasPrefix("agent-") && record.bottleCount == 3 && record.photoCount == 3)
    }

    @Test func aNamedNumberGetsTheBottleAndWineMayBeLeftOut() async throws {
        let cellar = try makeCellar()
        try addWine(cellar, number: 7, producer: "Korrell")
        let outcome = try await importing(request([#"{"wine_number":7,"bottle":{}}"#]), into: cellar)
        #expect(outcome.matchedWineNumbers == [7] && outcome.newWineNumbers.isEmpty)
        #expect(try cellar.wine(number: 7)?.inStockCount == 2)
        #expect(try cellar.wines().count == 1)
    }

    @Test func aSynonymResolvesToItsGrape() async throws {
        let cellar = try makeCellar()
        try cellar.seedGrapesIfEmpty()
        let outcome = try await importing(request([bottle(grapes: #"[{"canonical":"Pinot Grigio"}]"#)]), into: cellar)
        let wine = try #require(try cellar.wine(number: outcome.newWineNumbers[0]))
        #expect(wine.canonicalGrapeNames == ["Grauburgunder"])
        #expect(wine.grapeDisplayNames == ["Pinot Grigio"])
        #expect(try cellar.grapes().count == GrapeSeed.all.count)
    }

    @Test func aNewLabelNameIsLearned() async throws {
        let cellar = try makeCellar()
        _ = try await importing(request([bottle(
            grapes: #"[{"canonical":"Grauburgunder","label_name":"Pinot Grigio","color":"white"}]"#
        )]), into: cellar)
        #expect(try cellar.context.fetch(FetchDescriptor<GrapeAlias>()).map(\.alias) == ["Pinot Grigio"])
    }

    @Test func unknownNumberFailsTheWholeImport() async throws {
        let cellar = try makeCellar()
        let request = try request([bottle(producer: "Neu"), bottle(number: 99)])
        await #expect(throws: ImportError("Bottle 2: wine 99 isn’t in the cellar.")) {
            _ = try await importing(request, into: cellar)
        }
        #expect(try cellar.wines().isEmpty)
        #expect(try cellar.grapes().isEmpty)
        #expect(try cellar.importRecords().isEmpty)
    }

    @Test func aPhotoThatIsNoImageFails() async throws {
        let request = try request([#"{"photos":[{"name":"notes.txt","data":"aGVsbG8="}],"wine_number":1,"bottle":{}}"#])
        await #expect(throws: ImportError("The photo notes.txt can’t be read as an image.")) {
            _ = try await CellarImporter.prepare(request.bottles.map { $0.photos ?? [] })
        }
    }

    @Test func anEmptyCellarIsSeededOnce() throws {
        let cellar = try makeCellar()
        try cellar.seedGrapesIfEmpty()
        try cellar.seedGrapesIfEmpty()
        #expect(try cellar.grapes().count == GrapeSeed.all.count)

        let used = try makeCellar()
        try addWine(used, number: 1, producer: "Diel")
        try used.seedGrapesIfEmpty()
        #expect(try used.grapes().isEmpty)
    }

    // MARK: Rating and notes

    /// A bottle of Diel "Eierfels" 2023 that brings stars and notes.
    private func owned(rating: Int? = 4, notes: String? = "Saftig.", number: Int? = nil) -> String {
        var wine = #""producer":"Diel","name":"Eierfels","vintage":2023,"wine_type":"wine","import_confidence":1"#
        if let rating { wine += #","rating":\#(rating)"# }
        if let notes { wine += #","user_notes":"\#(notes)""# }
        let target = number.map { #""wine_number":\#($0),"# } ?? ""
        return #"{\#(target)"wine":{\#(wine)},"bottle":{}}"#
    }

    @Test func aNewWineGetsRatingAndNotes() async throws {
        let cellar = try makeCellar()
        let outcome = try await importing(request([owned()]), into: cellar)
        let wine = try #require(try cellar.wine(number: outcome.newWineNumbers[0]))
        #expect(wine.rating == 4)
        #expect(wine.userNotes == "Saftig.")
        #expect(wine.notes == nil)
        #expect(wine.dataSources["user_notes"] == .user)
        #expect(outcome.kept.isEmpty)
    }

    @Test func onlyWhatIsEmptyIsFilled() async throws {
        let cellar = try makeCellar()
        let wine = try addWine(cellar, number: 7, producer: "Diel", name: "Eierfels", vintage: 2023)
        wine.userNotes = "Von mir."
        try cellar.context.save()

        let outcome = try await importing(request([owned()]), into: cellar)
        #expect(outcome.matchedWineNumbers == [7])
        #expect(wine.userNotes == "Von mir.")
        #expect(wine.rating == 4)
        #expect(wine.dataSources["user_notes"] == nil)
        #expect(outcome.kept == [ImportOutcome.Kept(number: 7, fields: ["user_notes"])])
    }

    @Test func aRepeatedImportKeepsNothingAndDoublesNothing() async throws {
        let cellar = try makeCellar()
        _ = try await importing(request([owned()]), into: cellar)
        let outcome = try await importing(request([owned()]), into: cellar)
        let wine = try #require(try cellar.wine(number: 1))
        #expect(wine.userNotes == "Saftig." && wine.rating == 4)
        #expect(wine.inStockCount == 2)
        #expect(outcome.kept.isEmpty)
    }

    @Test func aWineNamedByNumberGetsThemTooAndKeepsWhatItHas() async throws {
        let cellar = try makeCellar()
        let wine = try addWine(cellar, number: 7, producer: "Korrell")
        _ = try await importing(request([owned(number: 7)]), into: cellar)
        #expect(wine.rating == 4 && wine.userNotes == "Saftig.")
        #expect(wine.producer == "Korrell" && wine.name == nil)

        let outcome = try await importing(
            request([owned(rating: 2, notes: "Anders.", number: 7), owned(rating: 1, notes: nil, number: 7)]), into: cellar
        )
        #expect(wine.rating == 4 && wine.userNotes == "Saftig.")
        #expect(outcome.kept == [ImportOutcome.Kept(number: 7, fields: ["rating", "user_notes"])])
    }

    @Test func aRatingOfSixImportsNothing() throws {
        #expect(throws: ImportError("Bottle 2: “rating” must be between 1 and 5.")) {
            _ = try request([owned(), owned(rating: 6)])
        }
    }
}

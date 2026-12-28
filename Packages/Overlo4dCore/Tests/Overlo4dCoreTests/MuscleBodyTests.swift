import Foundation
import Testing
@testable import Overlo4dCore

@Suite struct MuscleBodyTests {
    /// The pictures shipped with the app.
    private let folder = URL(filePath: #filePath)
        .appending(path: "../../../../../Resources/MuscleBody").standardizedFileURL

    private func shipped() throws -> MuscleBody {
        try JSONDecoder().decode(MuscleBody.self, from: Data(contentsOf: folder.appending(path: "manifest.json")))
    }

    /// A 16 × 8 picture of 4-pixel cells with chest in one cell and abs in another.
    private let small = Data(#"{"width":16,"height":8,"labelCell":4,"muscles":["chest","abs"],"places":{}}"#.utf8)
    private let labels = Data([1, 0, 0, 0,
                               0, 0, 0, 2])

    @Test func aTapFindsTheMuscleUnderIt() throws {
        let body = try JSONDecoder().decode(MuscleBody.self, from: small)
        #expect(body.muscle(atX: 1, y: 1, labels: labels, reach: 0) == "chest")
        #expect(body.muscle(atX: 13, y: 5, labels: labels, reach: 0) == "abs")
        #expect(body.muscle(atX: 9, y: 1, labels: labels, reach: 0) == nil)
    }

    @Test func aNearMissPicksTheClosestMuscle() throws {
        let body = try JSONDecoder().decode(MuscleBody.self, from: small)
        #expect(body.muscle(atX: 5, y: 1, labels: labels, reach: 20) == "chest")
        #expect(body.muscle(atX: 11, y: 5, labels: labels, reach: 20) == "abs")
    }

    @Test func tapsOutsideThePictureAndWrongGridsFindNothing() throws {
        let body = try JSONDecoder().decode(MuscleBody.self, from: small)
        #expect(body.muscle(atX: -40, y: -40, labels: labels, reach: 8) == nil)
        #expect(body.muscle(atX: 1, y: 1, labels: Data([1]), reach: 8) == nil)
    }

    @Test(arguments: ["male", "female"]) func everyShippedPictureIsComplete(sex: String) throws {
        let body = try shipped()
        for back in [false, true] {
            let name = MuscleBody.pictureName(sex: sex, back: back)
            let places = try #require(body.places[name])
            #expect(FileManager.default.fileExists(atPath: folder.appending(path: "\(name).png").path))
            for (muscle, place) in places {
                #expect(body.muscles.contains(muscle))
                #expect(FileManager.default.fileExists(atPath: folder.appending(path: "\(name)-\(muscle).png").path))
                #expect(place.x >= 0 && place.y >= 0)
                #expect(place.x + place.width <= body.width && place.y + place.height <= body.height)
            }
            let labels = try Data(contentsOf: folder.appending(path: "\(name).labels"))
            #expect(labels.count == (body.width / body.labelCell) * (body.height / body.labelCell))
        }
    }

    /// Every muscle the app tracks can be shown on each body, from the front or the back.
    @Test(arguments: ["male", "female"]) func everyMuscleShowsOnOneSide(sex: String) throws {
        let body = try shipped()
        let shown = [false, true].flatMap { body.places[MuscleBody.pictureName(sex: sex, back: $0)]?.keys.map { $0 } ?? [] }
        #expect(Set(shown) == Set(body.muscles))
        #expect(body.muscles.count == 18)
    }
}

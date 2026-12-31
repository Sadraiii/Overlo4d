import Foundation
import Testing
@testable import Overlo4dCore

@Suite struct ScannedFoodTests {
    private func scannedFood(_ number: Int) -> Food {
        var food = Food.quick(Nutrients(kcal: 100), name: "Item \(number)")
        food.barcode = "\(number)"
        return food
    }

    @Test func scannedFoodIsFoundAgainAndSurvivesASave() throws {
        var diary = FoodDiary()
        diary.rememberScanned(scannedFood(1))
        let saved = try JSONDecoder().decode(FoodDiary.self, from: JSONEncoder().encode(diary))
        #expect(saved.food(barcode: "1")?.name == "Item 1")
    }

    @Test func oldestScansAreDropped() {
        var diary = FoodDiary()
        for number in 0...FoodDiary.maxScanned { diary.rememberScanned(scannedFood(number)) }
        #expect(diary.scanned.count == FoodDiary.maxScanned)
        #expect(diary.food(barcode: "0") == nil)
    }

    @Test func diaryFromBeforeScansStillLoads() throws {
        let diary = try JSONDecoder().decode(FoodDiary.self, from: Data("{}".utf8))
        #expect(diary.scanned.isEmpty)
    }
}

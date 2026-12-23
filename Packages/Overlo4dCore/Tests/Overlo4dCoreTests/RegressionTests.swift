import Foundation
import Testing
@testable import Overlo4dCore

/// Edge cases that once crashed or gave wrong answers.
@Suite struct RegressionTests {
    private func url(_ text: String) throws -> URL { try #require(URL(string: text)) }

    // MARK: Numbers too big for Int

    @Test func linksWithHugeNumbersAreRejectedNotCrashing() throws {
        #expect(AppLink.parse(try url("overlo4d://reps?add=1e30")) == nil)
        #expect(AppLink.parse(try url("overlo4d://water?glasses=1e30")) == nil)
        #expect(AppLink.parse(try url("overlo4d://water?ml=1e30")) == nil)
        #expect(AppLink.parse(try url("overlo4d://rest?seconds=1e30")) == nil)
        #expect(AppLink.parse(try url("overlo4d://rest?seconds=-1e30")) == nil)
        // Ordinary values still work, and rest still clamps.
        #expect(AppLink.parse(try url("overlo4d://rest?seconds=99999")) == .rest(seconds: 1800))
        #expect(AppLink.parse(try url("overlo4d://water?glasses=2")) == .water(glasses: 2))
    }

    @Test func importWithHugeRepsSkipsTheValueNotCrashing() throws {
        let csv = """
        Date,Workout Name,Exercise Name,Set Order,Weight,Reps,Seconds
        2024-01-02 18:00:00,Push,Bench Press,1,100,1e30,
        2024-01-02 18:00:00,Push,Plank,2,,,1e300
        2024-01-02 18:00:00,Push,Bench Press,3,100,5,
        """
        let result = try WorkoutImport.parse(csv)
        let sets = result.workouts.flatMap(\.exercises).flatMap(\.sets)
        #expect(sets.contains { $0.reps == 5 })
        #expect(sets.allSatisfy { ($0.reps ?? 0) <= 1_000_000 && ($0.seconds ?? 0) <= 1_000_000_000 })
    }

    @Test func coachToolNumberTooBigForIntIsNil() {
        #expect(JSONValue.number(1e30).int == nil)
        #expect(JSONValue.number(-1e30).int == nil)
        #expect(JSONValue.number(7.6).int == 8)
    }

    // MARK: Food databases sending odd numbers

    @Test func openFoodFactsIgnoresNotANumber() throws {
        let json = #"""
        {"status":1,"code":"123","product":{"product_name":"Odd","nutriments":{"energy-kcal_100g":100,"proteins_100g":"nan","fat_100g":"inf","carbohydrates_100g":10}}}
        """#
        let food = try #require(OpenFoodFacts.parseProduct(Data(json.utf8)))
        #expect(food.per100.protein == 0)
        #expect(food.per100.fat == 0)
        // NaN can't be written to JSON, which would stop food.json from saving.
        #expect((try? JSONEncoder().encode(food)) != nil)
    }

    @Test func usdaIdThatIsNotAWholeNumberDoesNotCrash() {
        let json = #"""
        {"foods":[
          {"fdcId":1e300,"description":"Huge","foodNutrients":[{"nutrientId":1008,"value":50,"unitName":"KCAL"}]},
          {"fdcId":"inf","description":"Infinite","foodNutrients":[{"nutrientId":1008,"value":50,"unitName":"KCAL"}]},
          {"fdcId":42,"description":"Apple","foodNutrients":[{"nutrientId":1e300,"value":1},{"nutrientId":1008,"value":52,"unitName":"KCAL"}]}
        ]}
        """#
        let foods = USDAFoods.parseSearch(Data(json.utf8))
        #expect(foods.map(\.id) == ["usda:42"])
        #expect(foods.first?.per100.kcal == 52)
    }

    // MARK: Days and time zones

    /// Chile moves its clocks at midnight, so 6 hours after 17:30 isn't always 23:30.
    @Test func sleepDayUsesTheClockOnMidnightTimeChanges() throws {
        var chile = Calendar(identifier: .gregorian)
        chile.timeZone = try #require(TimeZone(identifier: "America/Santiago"))
        func local(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) throws -> Date {
            try #require(chile.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min)))
        }
        func day(_ y: Int, _ m: Int, _ d: Int) throws -> Date {
            chile.startOfDay(for: try local(y, m, d, 12, 0))
        }
        // Clocks jump from Saturday 24:00 to Sunday 01:00 on 7–8 September 2024:
        // a 17:30 nap on Saturday still belongs to Saturday.
        #expect(SleepAnalysis.day(for: try local(2024, 9, 7, 17, 30), calendar: chile) == (try day(2024, 9, 7)))
        // Clocks go back from Saturday 24:00 to 23:00 on 6 April 2024:
        // going to bed at 18:30 on Saturday is Sunday's night.
        #expect(SleepAnalysis.day(for: try local(2024, 4, 6, 18, 30), calendar: chile) == (try day(2024, 4, 7)))
        // Ordinary days are unchanged.
        #expect(SleepAnalysis.day(for: try local(2024, 5, 10, 23, 0), calendar: chile) == (try day(2024, 5, 11)))
        #expect(SleepAnalysis.day(for: try local(2024, 5, 10, 17, 59), calendar: chile) == (try day(2024, 5, 10)))
        #expect(SleepAnalysis.day(for: try local(2024, 5, 10, 18, 0), calendar: chile) == (try day(2024, 5, 11)))
    }

    /// "Last done yesterday" should mean yesterday on the calendar, not 24 hours ago.
    @Test func upNextCountsCalendarDays() throws {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = try #require(TimeZone(identifier: "UTC"))
        let now = try #require(utc.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 9)))
        let lastEvening = try #require(utc.date(from: DateComponents(year: 2026, month: 3, day: 9, hour: 20)))
        let thisMorning = try #require(utc.date(from: DateComponents(year: 2026, month: 3, day: 10, hour: 7)))
        let yesterday = UpNext.Candidate(id: UUID(), lastDone: lastEvening, muscles: [])
        let today = UpNext.Candidate(id: UUID(), lastDone: thisMorning, muscles: [])
        #expect(UpNext.pick(candidates: [yesterday], recovery: [:], now: now, calendar: utc)?.daysSince == 1)
        #expect(UpNext.pick(candidates: [today], recovery: [:], now: now, calendar: utc)?.daysSince == 0)
    }
}

import Foundation

/// Everything the food tracker saves: the log, your own foods, water and goals.
public struct FoodDiary: Codable, Equatable, Sendable {
    public var entries: [FoodEntry] = []
    /// Foods you created yourself.
    public var customFoods: [Food] = []
    /// Recently logged foods, newest first.
    public var recents: [Food] = []
    /// Foods found by barcode, newest first, so scanning them again works offline.
    public var scanned: [Food] = []
    /// Foods starred for quick logging, newest first.
    public var favorites: [Food] = []
    /// Glasses of water per day.
    public var water: [DayKey: Int] = [:]
    /// Active energy from Apple Health per day, kept so past days show what was burned.
    public var exercise: [DayKey: Double] = [:]
    public var profile: NutritionProfile?
    /// A calorie goal typed in by hand, used instead of the one worked out from the profile.
    public var customKcal: Double?
    public var waterGoal = Water.defaultGoalGlasses
    /// Whether active energy from Apple Health raises the day's budget, as in Lifesum.
    public var countsExercise = true
    /// Groups of foods logged together, like "Usual breakfast".
    public var savedMeals: [SavedMeal] = []
    /// Body weight logged in the app, in kg. Weights from Apple Health are merged in by the app.
    public var weights: [DayKey: Double] = [:]
    /// Whether logged food is also saved to Apple Health.
    public var savesToHealth = false
    /// Daily reminders to log breakfast, lunch and dinner.
    public var remindsMeals = false
    /// Packaged-food search shows products sold in Denmark, with Danish names. On by default on Danish phones.
    public var danishProducts = FoodDiary.isDanishPhone
    public var fasting = FastingLog()
    /// Calories for days with a workout; nil means every day has the same goal.
    public var trainingKcal: Double?
    /// The goal each day was eaten against, so changing goals later leaves past days as they were.
    public var dayGoals: [DayKey: Nutrients] = [:]
    public var recipes: [HomeRecipe] = []
    /// Days with a workout, filled in by the app from the workout log. Not saved.
    public var trainingDays: Set<DayKey> = []

    public static let maxRecents = 40
    public static let maxScanned = 500

    static var isDanishPhone: Bool { Locale.current.region?.identifier == "DK" }

    public init() {}

    // Missing keys decode to defaults so the file can grow without breaking old saves.
    private enum CodingKeys: String, CodingKey {
        case entries, customFoods, recents, scanned, water, exercise, profile, customKcal, waterGoal, countsExercise
        case savedMeals, weights, savesToHealth, remindsMeals, danishProducts, fasting
        case trainingKcal, dayGoals, recipes, favorites
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        entries = try container.decodeIfPresent([FoodEntry].self, forKey: .entries) ?? []
        customFoods = try container.decodeIfPresent([Food].self, forKey: .customFoods) ?? []
        recents = try container.decodeIfPresent([Food].self, forKey: .recents) ?? []
        scanned = try container.decodeIfPresent([Food].self, forKey: .scanned) ?? []
        favorites = try container.decodeIfPresent([Food].self, forKey: .favorites) ?? []
        water = try container.decodeIfPresent([String: Int].self, forKey: .water)?.mapKeys() ?? [:]
        exercise = try container.decodeIfPresent([String: Double].self, forKey: .exercise)?.mapKeys() ?? [:]
        profile = try container.decodeIfPresent(NutritionProfile.self, forKey: .profile)
        customKcal = try container.decodeIfPresent(Double.self, forKey: .customKcal)
        waterGoal = try container.decodeIfPresent(Int.self, forKey: .waterGoal) ?? Water.defaultGoalGlasses
        countsExercise = try container.decodeIfPresent(Bool.self, forKey: .countsExercise) ?? true
        savedMeals = try container.decodeIfPresent([SavedMeal].self, forKey: .savedMeals) ?? []
        weights = try container.decodeIfPresent([String: Double].self, forKey: .weights)?.mapKeys() ?? [:]
        savesToHealth = try container.decodeIfPresent(Bool.self, forKey: .savesToHealth) ?? false
        remindsMeals = try container.decodeIfPresent(Bool.self, forKey: .remindsMeals) ?? false
        danishProducts = try container.decodeIfPresent(Bool.self, forKey: .danishProducts) ?? Self.isDanishPhone
        fasting = try container.decodeIfPresent(FastingLog.self, forKey: .fasting) ?? FastingLog()
        trainingKcal = try container.decodeIfPresent(Double.self, forKey: .trainingKcal)
        dayGoals = try container.decodeIfPresent([String: Nutrients].self, forKey: .dayGoals)?.mapKeys() ?? [:]
        recipes = try container.decodeIfPresent([HomeRecipe].self, forKey: .recipes) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(entries, forKey: .entries)
        try container.encode(customFoods, forKey: .customFoods)
        try container.encode(recents, forKey: .recents)
        try container.encode(scanned, forKey: .scanned)
        try container.encode(favorites, forKey: .favorites)
        // String keys so the JSON is an object, not an array of pairs.
        try container.encode(Dictionary(uniqueKeysWithValues: water.map { ($0.key.rawValue, $0.value) }), forKey: .water)
        try container.encode(Dictionary(uniqueKeysWithValues: exercise.map { ($0.key.rawValue, $0.value) }), forKey: .exercise)
        try container.encodeIfPresent(profile, forKey: .profile)
        try container.encodeIfPresent(customKcal, forKey: .customKcal)
        try container.encode(waterGoal, forKey: .waterGoal)
        try container.encode(countsExercise, forKey: .countsExercise)
        try container.encode(savedMeals, forKey: .savedMeals)
        try container.encode(Dictionary(uniqueKeysWithValues: weights.map { ($0.key.rawValue, $0.value) }), forKey: .weights)
        try container.encode(savesToHealth, forKey: .savesToHealth)
        try container.encode(remindsMeals, forKey: .remindsMeals)
        try container.encode(danishProducts, forKey: .danishProducts)
        try container.encode(fasting, forKey: .fasting)
        try container.encodeIfPresent(trainingKcal, forKey: .trainingKcal)
        try container.encode(Dictionary(uniqueKeysWithValues: dayGoals.map { ($0.key.rawValue, $0.value) }), forKey: .dayGoals)
        try container.encode(recipes, forKey: .recipes)
    }

    // MARK: Goals

    /// The day's calorie and macro goal: the hand-typed calories if set, else the profile's, else 2000 kcal.
    public var goal: Nutrients {
        let split = profile?.macros ?? .balanced
        if let customKcal { return split.goal(kcal: customKcal) }
        return profile?.dailyGoal ?? split.goal(kcal: 2000)
    }

    /// The goal for one day: what was in force if the day is over, else today's settings.
    public func goal(for day: DayKey, today: DayKey = DayKey(.now)) -> Nutrients {
        if day < today, let saved = dayGoals[day] { return saved }
        guard let trainingKcal, trainingDays.contains(day) else { return goal }
        return (profile?.macros ?? .balanced).goal(kcal: trainingKcal)
    }

    /// Records today's goal, to be read back once the day is over. Without a goal of your own there is
    /// nothing to keep.
    public mutating func stampGoal(today: DayKey) {
        guard profile != nil || customKcal != nil else { return }
        dayGoals[today] = goal(for: today, today: today)
    }

    public func summary(for day: DayKey, today: DayKey = DayKey(.now)) -> DaySummary {
        DaySummary(entries: entries(on: day), goal: goal(for: day, today: today), exercise: countsExercise ? exercise[day] ?? 0 : 0)
    }

    // MARK: Log

    public func entries(on day: DayKey, meal: Meal? = nil) -> [FoodEntry] {
        entries
            .filter { $0.day == day && (meal == nil || $0.meal == meal) }
            .sorted { $0.loggedAt < $1.loggedAt }
    }

    public mutating func log(_ entry: FoodEntry) {
        entries.append(entry)
        remember(entry.food)
    }

    public mutating func update(_ entry: FoodEntry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index] = entry
    }

    public mutating func remove(_ id: UUID) {
        entries.removeAll { $0.id == id }
    }

    /// Logs a copy of every entry from `meal` on `source` into the same meal on `target`. Returns how many were copied.
    @discardableResult
    public mutating func copy(meal: Meal, from source: DayKey, to target: DayKey, at date: Date = .now) -> Int {
        let copies = entries(on: source, meal: meal).enumerated().map { offset, entry in
            FoodEntry(day: target, meal: meal, food: entry.food, grams: entry.grams, loggedAt: date.addingTimeInterval(Double(offset)))
        }
        entries += copies
        return copies.count
    }

    /// When the last meal was eaten, going back to yesterday. Entries added for another day than the
    /// one they were typed in on are skipped: their time says when they were typed, not eaten.
    public func lastMealTime(now: Date = .now, calendar: Calendar = .current) -> Date? {
        let yesterday = DayKey(now, calendar: calendar).adding(days: -1, calendar: calendar)
        return entries
            .filter { $0.day >= yesterday && $0.day == DayKey($0.loggedAt, calendar: calendar) && $0.loggedAt <= now }
            .map(\.loggedAt)
            .max()
    }

    /// Calories eaten on each of the `count` days ending with `last`, oldest first.
    public func calories(last count: Int, endingOn last: DayKey) -> [(day: DayKey, kcal: Double)] {
        (0..<count).reversed().map { back in
            let day = last.adding(days: -back)
            return (day, entries(on: day).reduce(0) { $0 + $1.nutrients.kcal })
        }
    }

    /// Days in a row, ending today or yesterday, with at least one food logged.
    public func streak(today: DayKey) -> Int {
        let logged = Set(entries.map(\.day))
        return Self.run(endingOn: today) { logged.contains($0) }
    }

    /// The share of the protein goal that counts as hitting it.
    public static let proteinHitShare = 0.9

    /// Days in a row the protein goal was reached.
    public func proteinStreak(today: DayKey) -> Int {
        let byDay = Dictionary(grouping: entries, by: \.day)
        return Self.run(endingOn: today) { day in
            guard let entries = byDay[day] else { return false }
            let protein = entries.reduce(0) { $0 + $1.nutrients.protein }
            return protein >= goal(for: day, today: today).protein * Self.proteinHitShare
        }
    }

    /// Days in a row the water goal was reached.
    public func waterStreak(today: DayKey) -> Int {
        Self.run(endingOn: today) { water[$0] ?? 0 >= waterGoal }
    }

    /// The longest runs ever, for milestones. Days are judged by their own goal.
    public func bestStreaks(today: DayKey) -> (logged: Int, protein: Int, water: Int) {
        let byDay = Dictionary(grouping: entries, by: \.day)
        let protein = byDay.filter { day, entries in
            entries.reduce(0) { $0 + $1.nutrients.protein } >= goal(for: day, today: today).protein * Self.proteinHitShare
        }
        let water = self.water.filter { $0.value >= waterGoal }
        return (
            Streaks.longestDayRun(Set(byDay.keys)),
            Streaks.longestDayRun(Set(protein.keys)),
            Streaks.longestDayRun(Set(water.keys))
        )
    }

    /// Consecutive days meeting `met`. Today doesn't break the run while it isn't over.
    private static func run(endingOn today: DayKey, _ met: (DayKey) -> Bool) -> Int {
        var day = met(today) ? today : today.adding(days: -1)
        var count = 0
        while met(day) {
            count += 1
            day = day.adding(days: -1)
        }
        return count
    }

    /// Earlier days that have something logged at `meal`, newest first.
    public func days(with meal: Meal, excluding day: DayKey, limit: Int = 30) -> [DayKey] {
        let days = Set(entries.filter { $0.meal == meal && $0.day != day }.map(\.day))
        return Array(days.sorted(by: >).prefix(limit))
    }

    // MARK: Saved meals

    /// Saves what was eaten at `meal` on `day` as a meal that can be logged again in one go.
    @discardableResult
    public mutating func saveMeal(named name: String, from meal: Meal, on day: DayKey) -> SavedMeal? {
        let items = entries(on: day, meal: meal).map { SavedMeal.Item(food: $0.food, grams: $0.grams) }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !items.isEmpty, !trimmed.isEmpty else { return nil }
        let saved = SavedMeal(name: trimmed, items: items)
        savedMeals.append(saved)
        return saved
    }

    /// Logs every food of a saved meal. Returns the new entries.
    @discardableResult
    public mutating func log(_ saved: SavedMeal, to meal: Meal, on day: DayKey, at date: Date = .now) -> [FoodEntry] {
        let new = saved.items.enumerated().map { offset, item in
            FoodEntry(day: day, meal: meal, food: item.food, grams: item.grams, loggedAt: date.addingTimeInterval(Double(offset)))
        }
        entries += new
        return new
    }

    public mutating func deleteSavedMeal(_ id: UUID) {
        savedMeals.removeAll { $0.id == id }
    }

    /// Replaces a saved meal after editing. One left with no foods is deleted, and a blank name
    /// keeps the old one.
    public mutating func update(_ saved: SavedMeal) {
        guard let index = savedMeals.firstIndex(where: { $0.id == saved.id }) else { return }
        guard !saved.items.isEmpty else { return deleteSavedMeal(saved.id) }
        var saved = saved
        let trimmed = saved.name.trimmingCharacters(in: .whitespacesAndNewlines)
        saved.name = trimmed.isEmpty ? savedMeals[index].name : trimmed
        savedMeals[index] = saved
    }

    // MARK: Recipes

    /// Adds or replaces a recipe. Food already logged from it keeps the values it was logged with.
    public mutating func save(_ recipe: HomeRecipe) {
        if let index = recipes.firstIndex(where: { $0.id == recipe.id }) {
            recipes[index] = recipe
        } else {
            recipes.append(recipe)
        }
        if let food = recipe.food, let index = recents.firstIndex(where: { $0.id == food.id }) { recents[index] = food }
    }

    public mutating func deleteRecipe(_ id: UUID) {
        guard let recipe = recipes.first(where: { $0.id == id }) else { return }
        recipes.removeAll { $0.id == id }
        recents.removeAll { $0.id == recipe.foodID }
    }

    // MARK: Foods

    /// Moves `food` to the front of the recents. Quick adds aren't kept.
    public mutating func remember(_ food: Food) {
        guard food.source != .quick else { return }
        recents.removeAll { $0.id == food.id }
        recents.insert(food, at: 0)
        if recents.count > Self.maxRecents { recents.removeLast(recents.count - Self.maxRecents) }
    }

    /// Keeps a food looked up by barcode for offline rescans.
    public mutating func rememberScanned(_ food: Food) {
        guard let barcode = food.barcode else { return }
        scanned.removeAll { $0.barcode == barcode }
        scanned.insert(food, at: 0)
        if scanned.count > Self.maxScanned { scanned.removeLast(scanned.count - Self.maxScanned) }
    }

    public mutating func save(custom food: Food) {
        if let index = customFoods.firstIndex(where: { $0.id == food.id }) {
            customFoods[index] = food
        } else {
            customFoods.append(food)
        }
        if let index = recents.firstIndex(where: { $0.id == food.id }) { recents[index] = food }
    }

    public mutating func deleteCustom(_ id: String) {
        customFoods.removeAll { $0.id == id }
        recents.removeAll { $0.id == id }
    }

    /// A food you already have with this barcode (your own, a recent one or an earlier scan), so scanning
    /// works offline the second time.
    public func food(barcode: String) -> Food? {
        (customFoods + favorites + recents + scanned).first { $0.barcode == barcode }
    }

    public func isFavorite(_ food: Food) -> Bool {
        favorites.contains { $0.id == food.id }
    }

    public mutating func toggleFavorite(_ food: Food) {
        if isFavorite(food) {
            favorites.removeAll { $0.id == food.id }
        } else {
            favorites.insert(food, at: 0)
        }
    }
}

/// Several foods saved under one name and logged together.
public struct SavedMeal: Codable, Hashable, Identifiable, Sendable {
    public struct Item: Codable, Hashable, Sendable {
        public var food: Food
        public var grams: Double

        public init(food: Food, grams: Double) {
            self.food = food
            self.grams = grams
        }
    }

    public var id: UUID
    public var name: String
    public var items: [Item]

    public init(id: UUID = UUID(), name: String, items: [Item]) {
        self.id = id
        self.name = name
        self.items = items
    }

    public var nutrients: Nutrients {
        items.reduce(.zero) { $0 + $1.food.nutrients(grams: $1.grams) }
    }
}

private extension Dictionary where Key == String {
    func mapKeys() -> [DayKey: Value] {
        Dictionary<DayKey, Value>(uniqueKeysWithValues: map { (DayKey(rawValue: $0.key), $0.value) })
    }
}

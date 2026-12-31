import Foundation

/// A recipe you built from ingredients. It is logged like any food, one serving at a time.
public struct HomeRecipe: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var items: [SavedMeal.Item]
    /// How many servings the whole recipe makes.
    public var servings: Double

    public init(id: UUID = UUID(), name: String, items: [SavedMeal.Item] = [], servings: Double = 1) {
        self.id = id
        self.name = name
        self.items = items
        self.servings = servings
    }

    public var foodID: String { "recipe-\(id.uuidString)" }
    public var grams: Double { items.reduce(0) { $0 + $1.grams } }
    public var total: Nutrients { items.reduce(.zero) { $0 + $1.food.nutrients(grams: $1.grams) } }
    public var perServing: Nutrients { total.scaled(by: 1 / max(servings, 1)) }

    /// The recipe as a food, nil while it has no ingredients. Saved as a custom food so that older
    /// versions of the app can still read a diary holding one.
    public var food: Food? {
        guard grams > 0 else { return nil }
        return Food(
            id: foodID, name: name, per100: total.scaled(by: 100 / grams),
            servingGrams: grams / max(servings, 1), servingLabel: "1 serving", source: .custom
        )
    }
}

import SwiftUI
import Overlo4dCore
import Overlo4dKit

/// A food and its amount while a saved meal or recipe is being edited.
struct EditableFoodItem: Identifiable {
    let id = UUID()
    var food: Food
    var grams: Double?

    init(_ item: SavedMeal.Item) {
        food = item.food
        grams = item.grams
    }

    /// Nil while the amount is empty or zero.
    var item: SavedMeal.Item? {
        grams.flatMap { $0 > 0 ? SavedMeal.Item(food: food, grams: $0) : nil }
    }
}

/// The foods of a saved meal or recipe: change amounts, swipe to remove, add more.
struct FoodItemsSection: View {
    @Binding var items: [EditableFoodItem]
    @State private var adding = false

    var body: some View {
        Section {
            ForEach($items) { $item in
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.food.name).font(Typo.body(15, .medium)).lineLimit(2)
                        Text(Fmt.kcal(item.food.nutrients(grams: item.grams ?? 0).kcal))
                            .font(Typo.body(12.5))
                            .foregroundStyle(Theme.ink3)
                    }
                    Spacer()
                    NumberField(value: $item.grams, placeholder: "0", decimal: true)
                        .frame(width: 84)
                        .accessibilityLabel("Grams of \(item.food.name)")
                    Text("g").font(Typo.body(13, .semibold)).foregroundStyle(Theme.ink3)
                }
            }
            .onDelete { items.remove(atOffsets: $0) }
            Button("Add food", systemImage: "plus") { adding = true }
        } header: {
            Text("Foods").eyebrow(11)
        }
        .cardRow()
        .sheet(isPresented: $adding) {
            FoodPickerSheet { items.append(EditableFoodItem($0)) }
        }
    }
}

/// Choose a food already on the phone: your own, recently logged (which includes anything scanned or
/// found online) and the built-in list.
private struct FoodPickerSheet: View {
    let onPick: (SavedMeal.Item) -> Void

    @Environment(FoodStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private static let resultLimit = 40

    private var results: [Food] {
        let recents = store.diary.recents
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return recents }
        let known = FoodSearch.filter(recents, query: trimmed)
        let ids = Set(known.map(\.id))
        return Array((known + store.localResults(trimmed).filter { !ids.contains($0.id) }).prefix(Self.resultLimit))
    }

    var body: some View {
        NavigationStack {
            List(results) { food in
                NavigationLink(value: food) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(food.name).font(Typo.body(15, .medium))
                        Text("\(Fmt.kcal(food.per100.kcal)) · 100 g").font(Typo.body(12.5)).foregroundStyle(Theme.ink3)
                    }
                }
                .cardRow()
            }
            .screenBackground()
            .overlay {
                if results.isEmpty {
                    if query.isEmpty {
                        EmptyStateView(symbol: "magnifyingglass", title: "Search for a food", message: "Type a name, for example rice or egg.")
                    } else {
                        ContentUnavailableView.search(text: query)
                    }
                }
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search food")
            .navigationTitle("Add food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
            }
            .navigationDestination(for: Food.self) { food in
                FoodAmountView(food: food, meal: .snack, confirmTitle: "Add", picksMeal: false) { grams, _ in
                    onPick(SavedMeal.Item(food: food, grams: grams))
                    dismiss()
                }
            }
        }
    }
}

/// Rename a saved meal and change what is in it. Removing every food deletes the meal.
struct SavedMealEditor: View {
    let meal: SavedMeal

    @Environment(FoodStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var items: [EditableFoodItem]

    init(meal: SavedMeal) {
        self.meal = meal
        _name = State(initialValue: meal.name)
        _items = State(initialValue: meal.items.map(EditableFoodItem.init))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") { TextField("Name", text: $name) }.cardRow()
                FoodItemsSection(items: $items)
            }
            .screenBackground()
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .navigationTitle("Edit meal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        store.update(SavedMeal(id: meal.id, name: name, items: items.compactMap(\.item)))
                        dismiss()
                    }
                }
            }
        }
    }
}

/// Build or change one of your own recipes.
struct RecipeEditor: View {
    let recipe: HomeRecipe

    @Environment(FoodStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var servings: Int
    @State private var items: [EditableFoodItem]

    private static let maxServings = 50

    init(recipe: HomeRecipe = HomeRecipe(name: "")) {
        self.recipe = recipe
        _name = State(initialValue: recipe.name)
        _servings = State(initialValue: Int(recipe.servings.rounded()))
        _items = State(initialValue: recipe.items.map(EditableFoodItem.init))
    }

    private var draft: HomeRecipe {
        HomeRecipe(
            id: recipe.id, name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            items: items.compactMap(\.item), servings: Double(servings)
        )
    }

    var body: some View {
        let draft = draft
        NavigationStack {
            Form {
                Section("Name") { TextField("e.g. Chicken and rice", text: $name) }.cardRow()
                FoodItemsSection(items: $items)
                Section {
                    Stepper("Makes \(servings) \(servings == 1 ? "serving" : "servings")", value: $servings, in: 1...Self.maxServings)
                    if draft.grams > 0 {
                        Text("Per serving: \(Fmt.kcal(draft.perServing.kcal)) · \(Fmt.grams(draft.perServing.protein)) protein · \(Fmt.grams(draft.grams / Double(servings)))")
                            .font(Typo.body(13))
                            .foregroundStyle(Theme.ink2)
                    }
                }
                .cardRow()
            }
            .screenBackground()
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .navigationTitle(recipe.name.isEmpty ? "New recipe" : "Edit recipe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        store.save(draft)
                        dismiss()
                    }
                    .disabled(draft.name.isEmpty || draft.items.isEmpty)
                }
            }
        }
    }
}

/// Copy a meal from any earlier day, not only yesterday.
struct CopyMealSheet: View {
    let meal: Meal
    let day: DayKey

    @Environment(FoodStore.self) private var food
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let days = food.diary.days(with: meal, excluding: day)
        NavigationStack {
            List(days, id: \.self) { source in
                let entries = food.entries(source, meal: meal)
                Button {
                    food.copy(meal: meal, from: source, to: day)
                    dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(Fmt.day(source)) · \(Fmt.kcal(entries.reduce(0) { $0 + $1.nutrients.kcal }))")
                            .font(Typo.body(15, .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(entries.map(\.food.name).joined(separator: ", "))
                            .font(Typo.body(12.5))
                            .foregroundStyle(Theme.ink3)
                            .lineLimit(2)
                    }
                }
                .cardRow()
            }
            .screenBackground()
            .navigationTitle("Copy \(meal.label.lowercased())")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

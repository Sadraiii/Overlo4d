import SwiftUI
import Overlo4dCore
import Overlo4dKit

/// Works out a calorie and macro goal from body, activity and goal, or takes one typed in.
struct FoodGoalsSheet: View {
    @Environment(FoodStore.self) private var store
    @Environment(HealthManager.self) private var health
    @Environment(\.dismiss) private var dismiss

    @State private var profile: NutritionProfile
    @State private var age: Int?
    @State private var height: Double?
    /// Body weights are typed in the chosen unit.
    @State private var weight: Double?
    @State private var usesCustom: Bool
    @State private var customKcal: Double? = nil
    @State private var usesTrainingGoal = false
    @State private var trainingKcal: Double? = nil
    @State private var waterGoal: Int
    @State private var countsExercise: Bool
    @State private var target: Double? = nil
    @State private var savesToHealth = false
    @State private var remindsMeals = false

    init() {
        // Filled from the store in onAppear; State needs a starting value.
        let profile = NutritionProfile()
        _profile = State(initialValue: profile)
        _age = State(initialValue: profile.age)
        _height = State(initialValue: profile.heightCm)
        _weight = State(initialValue: Fmt.bodyInput(profile.weightKg))
        _usesCustom = State(initialValue: false)
        _waterGoal = State(initialValue: Water.defaultGoalGlasses)
        _countsExercise = State(initialValue: true)
    }

    private var draft: NutritionProfile {
        var draft = profile
        draft.age = min(max(age ?? profile.age, 14), 100)
        draft.heightCm = min(max(height ?? profile.heightCm, 120), 230)
        draft.weightKg = min(max(weight.map(Units.weight.toKg) ?? profile.weightKg, 35), 250)
        draft.targetKg = profile.goal == .maintain ? nil : target.map(Units.weight.toKg).flatMap { (35...250).contains($0) ? $0 : nil }
        return draft
    }

    /// Suggested on top of the everyday goal for a day with a workout.
    private static let trainingExtraKcal = 250

    private var goalKcal: Double {
        usesCustom ? (customKcal ?? draft.dailyKcal) : draft.dailyKcal
    }

    var body: some View {
        let goal = draft.macros.goal(kcal: goalKcal)
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Daily goal").eyebrow(11)
                        HStack(alignment: .lastTextBaseline, spacing: 6) {
                            Text("\(Int(goalKcal).formatted())")
                                .font(Typo.display(56))
                                .monospacedDigit()
                                .contentTransition(.numericText())
                            Text("kcal").eyebrow(13)
                        }
                        HStack(spacing: 14) {
                            ForEach(Macro.allCases, id: \.self) { macro in
                                HStack(spacing: 5) {
                                    Circle().fill(macro.color).frame(width: 7, height: 7)
                                    Text("\(macro.label) \(Int(macro.value(goal))) g")
                                }
                            }
                        }
                        .font(Typo.body(13, .semibold))
                        .foregroundStyle(Theme.ink2)
                        if !usesCustom {
                            Text("Maintenance about \(Fmt.kcal(draft.maintenanceKcal.rounded())). Resting \(Fmt.kcal(draft.restingKcal.rounded())).")
                                .font(Typo.body(12.5))
                                .foregroundStyle(Theme.ink3)
                        }
                    }
                    .padding(.vertical, 6)
                    .animation(.snappy, value: goalKcal)
                }
                .cardRow()

                Section {
                    Picker("Goal", selection: $profile.goal) {
                        ForEach(NutritionProfile.Goal.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
                    if profile.goal != .maintain {
                        Picker("Per week", selection: $profile.weeklyRateKg) {
                            ForEach(NutritionProfile.weeklyRates, id: \.self) { Text(Fmt.body($0)).tag($0) }
                        }
                        .font(Typo.body(16))
                        LabeledNumber(label: "Goal weight", unit: Fmt.unit, value: $target, placeholder: "–")
                    }
                } header: {
                    Text("Goal").eyebrow(11)
                } footer: {
                    VStack(alignment: .leading, spacing: 6) {
                        if !usesCustom, profile.goal != .maintain {
                            Text(planText)
                        }
                        if profile.goal == .lose && profile.weeklyRateKg > 0.75 {
                            Text("Losing more than \(Fmt.body(0.75)) a week makes it hard to keep muscle. Keep protein high.")
                        }
                    }
                    .font(Typo.body(12.5))
                    .foregroundStyle(Theme.ink3)
                }
                .cardRow()

                Section {
                    Picker("Sex", selection: $profile.sex) {
                        ForEach(NutritionProfile.Sex.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 12))
                    LabeledNumberInt(label: "Age", unit: "yrs", value: $age)
                    LabeledNumber(label: "Height", unit: "cm", value: $height)
                    LabeledNumber(label: "Weight", unit: Fmt.unit, value: $weight)
                    if let latest = health.weights.last {
                        Button("Use \(Fmt.body(latest.kg)) from Apple Health") { weight = Fmt.bodyInput(latest.kg) }
                            .font(Typo.body(14, .semibold))
                    }
                } header: {
                    Text("You").eyebrow(11)
                }
                .cardRow()

                Section {
                    Picker("Activity", selection: $profile.activity) {
                        ForEach(NutritionProfile.Activity.allCases) { activity in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(activity.label).font(Typo.body(16))
                                Text(activity.detail).font(Typo.body(12.5)).foregroundStyle(Theme.ink3)
                            }
                            .tag(activity)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("Activity").eyebrow(11)
                }
                .cardRow()

                Section {
                    ForEach(MacroSplit.presets, id: \.name) { preset in
                        Button {
                            profile.macros = preset.split
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name).font(Typo.body(16)).foregroundStyle(Theme.ink)
                                    Text("Carbs \(preset.split.carbs)% · Protein \(preset.split.protein)% · Fat \(preset.split.fat)%")
                                        .font(Typo.body(12.5))
                                        .foregroundStyle(Theme.ink3)
                                }
                                Spacer()
                                if profile.macros == preset.split {
                                    Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(Theme.accent)
                                        .accessibilityHidden(true)
                                }
                            }
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(profile.macros == preset.split ? .isSelected : [])
                    }
                } header: {
                    Text("Macros").eyebrow(11)
                } footer: {
                    Text("For building muscle, aim for about \(Units.weight == .kg ? "1.6–2.2 g of protein per kg" : "0.7–1 g of protein per lb") of body weight: \(Int(draft.weightKg * 1.6))–\(Int(draft.weightKg * 2.2)) g for you.")
                        .font(Typo.body(12.5))
                        .foregroundStyle(Theme.ink3)
                }
                .cardRow()

                Section {
                    Toggle("Set calories myself", isOn: $usesCustom.animation(.snappy))
                        .font(Typo.body(16))
                    if usesCustom {
                        LabeledNumber(label: "Calories", unit: "kcal", value: $customKcal, placeholder: "\(Int(draft.dailyKcal))")
                        if let customKcal, customKcal < 800 {
                            Text("Enter at least 800 kcal, or the calculated goal is used.")
                                .font(Typo.body(12.5))
                                .foregroundStyle(Theme.danger)
                        }
                    }
                    Toggle("Different goal on training days", isOn: $usesTrainingGoal.animation(.snappy))
                        .font(Typo.body(16))
                    if usesTrainingGoal {
                        LabeledNumber(label: "Training days", unit: "kcal", value: $trainingKcal, placeholder: "\(Int(goalKcal) + Self.trainingExtraKcal)")
                        Text("Days with a workout, or with a session in your training schedule. Other days keep the goal above.")
                            .font(Typo.body(12.5))
                            .foregroundStyle(Theme.ink3)
                    }
                    Toggle("Add exercise calories", isOn: $countsExercise)
                        .font(Typo.body(16))
                    Stepper("Water: \(waterGoal) glasses (\(Water.litres(glasses: waterGoal).formatted()) L)", value: $waterGoal, in: 1...20)
                        .font(Typo.body(16))
                    Toggle("Meal reminders", isOn: $remindsMeals)
                        .font(Typo.body(16))
                    if health.isConnected {
                        Toggle("Save food to Apple Health", isOn: $savesToHealth)
                            .font(Typo.body(16))
                    }
                } header: {
                    Text("More").eyebrow(11)
                } footer: {
                    Text(health.isConnected
                        ? "Exercise calories are your active energy from Apple Health, added to the day's budget."
                        : "Connect Apple Health in Settings to add exercise calories to the day's budget.")
                        .font(Typo.body(12.5))
                        .foregroundStyle(Theme.ink3)
                }
                .cardRow()

                Section {
                    Toggle("Danish products", isOn: Binding(get: { store.danishProducts }, set: { store.danishProducts = $0 }))
                        .font(Typo.body(16))
                    if store.hasRecipeKey {
                        HStack {
                            Label("Spoonacular recipes on", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(Theme.good)
                            Spacer()
                            Button("Remove", role: .destructive) { store.setKey("", account: FoodKeys.spoonacularAccount) }
                                .buttonStyle(.borderless)
                                .contentShape(Rectangle().inset(by: -12))
                        }
                        .font(Typo.body(15))
                    } else {
                        RecipeKeySetup()
                    }
                    KeyField(
                        title: "USDA key (optional)",
                        isSet: store.hasUSDAKey,
                        link: USDAFoods.signUpURL,
                        onSave: { store.setKey($0, account: FoodKeys.usdaAccount) }
                    )
                } header: {
                    Text("Online data").eyebrow(11)
                } footer: {
                    Text("Food search uses Open Food Facts for packaged food (with Danish products on, only products sold in Denmark, with their Danish names) and USDA FoodData Central for everyday foods. USDA works without a key, but a free key allows far more searches.")
                        .font(Typo.body(12.5))
                        .foregroundStyle(Theme.ink3)
                }
                .cardRow()
            }
            .screenBackground()
            .scrollDismissesKeyboard(.interactively)
            .keyboardDoneButton()
            .navigationTitle("Food goals")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", action: save)
                }
            }
            .onAppear(perform: load)
        }
    }

    /// "That's 550 kcal a day under maintenance. You'd reach 75 kg around 12 Feb."
    private var planText: String {
        let plan = draft
        let change = Int(abs(plan.dailyChangeKcal).rounded())
        var text = "That's \(change.formatted()) kcal a day \(plan.dailyChangeKcal < 0 ? "under" : "over") maintenance."
        if plan.isAtFloor {
            text += " Held at the safe minimum, so expect about \(Fmt.body(plan.effectiveWeeklyRateKg)) a week."
        }
        if let date = plan.targetDate(from: .now), let target = plan.targetKg {
            text += " You'd reach \(Fmt.body(target)) around \(date.formatted(.dateTime.day().month(.abbreviated).year()))."
        }
        return text
    }

    private func load() {
        var profile = store.profile ?? NutritionProfile()
        if store.profile == nil, let latest = health.weights.last {
            profile.weightKg = (latest.kg * 10).rounded() / 10
        }
        self.profile = profile
        age = profile.age
        height = profile.heightCm
        weight = Fmt.bodyInput(profile.weightKg)
        usesCustom = store.customKcal != nil
        customKcal = store.customKcal
        usesTrainingGoal = store.trainingKcal != nil
        trainingKcal = store.trainingKcal
        waterGoal = store.waterGoal
        countsExercise = store.countsExercise
        target = profile.targetKg.map(Fmt.bodyInput)
        savesToHealth = store.savesToHealth
        remindsMeals = store.remindsMeals
    }

    private func save() {
        store.profile = draft
        store.customKcal = usesCustom ? customKcal.flatMap { $0 >= 800 ? $0.rounded() : nil } : nil
        store.trainingKcal = usesTrainingGoal
            ? trainingKcal.flatMap { $0 >= 800 ? $0.rounded() : nil } ?? goalKcal + Double(Self.trainingExtraKcal)
            : nil
        store.waterGoal = waterGoal
        store.countsExercise = countsExercise
        // Not connected (e.g. just restored): keep the choice rather than turning it off.
        if health.isConnected { store.savesToHealth = savesToHealth }
        if remindsMeals != store.remindsMeals { store.remindsMeals = remindsMeals }
        dismiss()
    }
}

/// Whole-number version of `LabeledNumber`.
private struct LabeledNumberInt: View {
    let label: String
    let unit: String
    @Binding var value: Int?

    var body: some View {
        HStack {
            Text(label).font(Typo.body(16))
            Spacer()
            NumberField(value: $value, placeholder: "0")
                .frame(width: 96)
            Text(unit)
                .font(Typo.body(14))
                .foregroundStyle(Theme.ink3)
                .frame(width: 34, alignment: .leading)
        }
    }
}

/// An optional API key: shows whether one is saved, a sign-up link and a field to paste it.
private struct KeyField: View {
    let title: String
    let isSet: Bool
    let link: URL
    let onSave: (String) -> Void
    @State private var key = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(Typo.body(15, .semibold))
                Spacer()
                if isSet {
                    Button("Remove", role: .destructive) { onSave("") }
                        .font(Typo.body(14))
                        .buttonStyle(.borderless)
                        .contentShape(Rectangle().inset(by: -12))
                } else {
                    Link("Get one", destination: link).font(Typo.body(14, .semibold))
                        .contentShape(Rectangle().inset(by: -12))
                }
            }
            if !isSet {
                HStack(spacing: 8) {
                    SecureField("Paste key", text: $key)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(Typo.body(15))
                        .padding(.horizontal, 12)
                        .frame(height: 40)
                        .background(Theme.paper, in: .rect(cornerRadius: 12))
                    Button("Save") { onSave(key); key = "" }
                        .buttonStyle(.smallPrimary)
                        .disabled(key.trimmingCharacters(in: .whitespaces).count < 10)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

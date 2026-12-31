import Overlo4dCore
import Overlo4dKit
import SwiftUI

/// Create or edit a custom exercise. Muscles are picked by tapping the body figure.
struct ExerciseEditor: View {
    @Environment(GymStore.self) private var gym
    @Environment(\.dismiss) private var dismiss
    var onSave: (ExerciseDef) -> Void

    @State private var exercise: ExerciseDef
    /// Once the group is picked by hand it no longer follows the first primary muscle.
    @State private var groupPicked: Bool
    @State private var confirmingDelete = false
    @State private var showingMuscleList = false
    private let isNew: Bool

    init(exercise: ExerciseDef? = nil, onSave: @escaping (ExerciseDef) -> Void = { _ in }) {
        let blank = ExerciseDef(
            name: "",
            muscle: .chest,
            kind: .weightReps,
            isCustom: true,
            equipment: nil,
            primaryMuscles: [],
            secondaryMuscles: []
        )
        _exercise = State(initialValue: exercise ?? blank)
        _groupPicked = State(initialValue: exercise != nil)
        isNew = exercise == nil
        self.onSave = onSave
    }

    private var trimmedName: String { exercise.name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Name", text: $exercise.name)
                        .font(Typo.display(28))
                }
                .cardRow()

                Section {
                    VStack(spacing: 16) {
                        AnatomyFigure(
                            primary: Set(exercise.primary),
                            secondary: Set(exercise.secondary),
                            tertiary: Set(exercise.tertiary),
                            onTap: toggle,
                            labels: true
                        )
                        .frame(height: 300)
                        .frame(maxWidth: .infinity)
                        // Taps on a drawing can't be made with VoiceOver; the list below does the same.
                        .accessibilityElement()
                        .accessibilityLabel("Body figure. Pick muscles in the muscle list.")
                        MuscleLegend(primary: exercise.primary, secondary: exercise.secondary, tertiary: exercise.tertiary, horizontal: true)
                    }
                    .padding(.vertical, 10)
                    .sensoryFeedback(.selection, trigger: exercise.primary + exercise.secondary + exercise.tertiary)

                    // For small muscles that are hard to tap, and for VoiceOver.
                    DisclosureGroup("Muscle list", isExpanded: $showingMuscleList) {
                        ForEach(Muscle.allCases) { muscle in
                            Picker(muscle.label, selection: Binding(get: { role(of: muscle) }, set: { setRole($0, for: muscle) })) {
                                Text("Off").tag(MuscleRole?.none)
                                ForEach(MuscleRole.allCases, id: \.self) { Text($0.label).tag(Optional($0)) }
                            }
                        }
                    }
                    .font(Typo.body(16))
                } header: {
                    Text("Muscles").eyebrow(11)
                } footer: {
                    Text("Tap once for primary, twice for secondary, three times for tertiary (stabilisers).")
                        .font(Typo.body(13))
                        .foregroundStyle(Theme.ink3)
                }
                .cardRow()

                Section {
                    Picker("Group", selection: Binding(get: { exercise.muscle }, set: { exercise.muscle = $0; groupPicked = true })) {
                        ForEach(MuscleGroup.allCases) { Text($0.label).tag($0) }
                    }
                    Picker("Equipment", selection: $exercise.equipment) {
                        Text("None").tag(Equipment?.none)
                        ForEach(Equipment.allCases) { Text($0.label).tag(Optional($0)) }
                    }
                    Picker("Grip", selection: $exercise.grip) {
                        Text("None").tag(Grip?.none)
                        ForEach(Grip.allCases) { Text($0.label).tag(Optional($0)) }
                    }
                    Picker("Force", selection: $exercise.force) {
                        Text("None").tag(Force?.none)
                        ForEach(Force.allCases) { Text($0.label).tag(Optional($0)) }
                    }
                    Picker("Type", selection: $exercise.kind) {
                        ForEach(ExerciseKind.allCases) { Text($0.label).tag($0) }
                    }
                }
                .font(Typo.body(16))
                .cardRow()

                if !isNew && !gym.isUsed(exercise) {
                    Section {
                        Button("Delete exercise", role: .destructive) { confirmingDelete = true }
                            .font(Typo.body(16, .semibold))
                    }
                    .cardRow()
                }
            }
            .screenBackground()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(isNew ? "New exercise" : "Edit exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark", action: save)
                        .disabled(trimmedName.isEmpty)
                }
            }
            .confirmationDialog("Delete \(trimmedName)?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    gym.deleteExercise(exercise)
                    dismiss()
                }
            }
        }
    }

    private func role(of muscle: Muscle) -> MuscleRole? {
        if exercise.primary.contains(muscle) { return .primary }
        if exercise.secondary.contains(muscle) { return .secondary }
        if exercise.tertiary.contains(muscle) { return .tertiary }
        return nil
    }

    /// Cycles a muscle: not worked → primary → secondary → tertiary → not worked.
    private func toggle(_ muscle: Muscle) {
        let next: MuscleRole? = switch role(of: muscle) {
        case nil: .primary
        case .primary?: .secondary
        case .secondary?: .tertiary
        case .tertiary?: nil
        }
        setRole(next, for: muscle)
    }

    private func setRole(_ newRole: MuscleRole?, for muscle: Muscle) {
        var primary = exercise.primary.filter { $0 != muscle }
        var secondary = exercise.secondary.filter { $0 != muscle }
        var tertiary = exercise.tertiary.filter { $0 != muscle }
        switch newRole {
        case .primary: primary.append(muscle)
        case .secondary: secondary.append(muscle)
        case .tertiary: tertiary.append(muscle)
        case nil: break
        }
        exercise.primaryMuscles = primary
        exercise.secondaryMuscles = secondary
        exercise.tertiaryMuscles = tertiary
        if !groupPicked, let first = primary.first {
            exercise.muscle = first.group
        }
    }

    private func save() {
        exercise.name = trimmedName
        if isNew {
            gym.addExercise(exercise)
        } else {
            gym.updateExercise(exercise)
        }
        onSave(exercise)
        dismiss()
    }
}

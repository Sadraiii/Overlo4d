import SwiftUI
import Overlo4dCore
import Overlo4dKit

/// The weight you're working up to on one exercise, on the exercise screen.
struct LiftGoalCard: View {
    @Environment(GymStore.self) private var gym
    let exercise: ExerciseDef
    @State private var editing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Goal").display(16)
                Spacer()
                Button(gym.liftGoal(for: exercise.id) == nil ? "Set a goal" : "Change") { editing = true }
                    .font(Typo.body(13, .semibold))
                    .contentShape(Rectangle().inset(by: -14))
            }
            if let goal = gym.liftGoal(for: exercise.id) {
                LiftGoalProgress(goal: goal)
            } else {
                Text("Pick a weight to work up to and follow how close you are.")
                    .font(Typo.body(13.5))
                    .foregroundStyle(Theme.ink3)
            }
        }
        .card(padding: 14)
        .sheet(isPresented: $editing) { LiftGoalSheet(exercise: exercise) }
    }
}

struct LiftGoalProgress: View {
    @Environment(GymStore.self) private var gym
    let goal: LiftGoal

    var body: some View {
        let best = gym.heaviestLift(for: goal.exerciseID)
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(Fmt.load(best)) / \(Fmt.mass(goal.targetKg))")
                    .font(Typo.display(24))
                    .monospacedDigit()
                Spacer()
                Text(goal.isReached(bestKg: best) ? "Reached" : "\(Fmt.mass(goal.targetKg - best)) to go")
                    .font(Typo.body(13, .semibold))
                    .foregroundStyle(goal.isReached(bestKg: best) ? Theme.good : Theme.ink2)
            }
            ProgressView(value: goal.progress(bestKg: best))
                .tint(goal.isReached(bestKg: best) ? Theme.good : Theme.accent)
        }
        .accessibilityElement(children: .combine)
    }
}

/// All goals, on Progress.
struct LiftGoalsCard: View {
    @Environment(GymStore.self) private var gym

    var body: some View {
        if !gym.liftGoals.isEmpty {
            SectionHead("Goals")
            VStack(spacing: 14) {
                ForEach(gym.liftGoals) { goal in
                    if let exercise = gym.exercise(goal.exerciseID) {
                        NavigationLink(value: exercise) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(exercise.name).font(Typo.body(15, .semibold))
                                LiftGoalProgress(goal: goal)
                            }
                            .foregroundStyle(Theme.ink)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .card(padding: 14)
        }
    }
}

private struct LiftGoalSheet: View {
    @Environment(GymStore.self) private var gym
    @Environment(\.dismiss) private var dismiss
    let exercise: ExerciseDef
    /// In the chosen unit.
    @State private var target: Double?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledNumber(label: "Target weight", unit: Fmt.unit, value: $target)
                } footer: {
                    Text("Your heaviest set of \(exercise.name) counts, warm-ups left out.")
                }
                .cardRow()
                if gym.liftGoal(for: exercise.id) != nil {
                    Section {
                        Button("Remove goal", role: .destructive) {
                            gym.removeLiftGoal(for: exercise.id)
                            dismiss()
                        }
                    }
                    .cardRow()
                }
            }
            .screenBackground()
            .keyboardDoneButton()
            .navigationTitle("Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") {
                        if let target { gym.setLiftGoal(for: exercise.id, targetKg: Units.weight.toKg(target)) }
                        dismiss()
                    }
                    .disabled((target ?? 0) <= 0)
                }
            }
            .onAppear {
                target = gym.liftGoal(for: exercise.id).map { Units.weight.fromKg($0.targetKg) }
            }
        }
        .presentationDetents([.medium])
    }
}

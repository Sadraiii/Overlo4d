import Overlo4dCore
import SwiftUI

struct WatchWorkoutView: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        TabView {
            if let session = model.session {
                SetView(session: session)
                ControlsView()
            }
        }
        .tabViewStyle(.verticalPage)
    }
}

/// The set to do now, or the rest countdown after it.
private struct SetView: View {
    @Environment(WatchModel.self) private var model
    let session: WatchSession
    @State private var editing: WatchField?

    private static let poundsPerKilo = 2.2046226218
    private static let metersPerKilometer = 1000.0
    private var usesPounds: Bool { model.state.unit == "lb" }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text("\(session.setsDone)/\(session.setsTotal)")
                Spacer()
                if let heartRate = model.recorder.heartRate {
                    Label("\(heartRate)", systemImage: "heart.fill").foregroundStyle(.red)
                }
            }
            .font(.caption)
            .monospacedDigit()
            if let next = session.next {
                let exercise = session.exercises[next.exercise]
                let set = exercise.sets[next.set]
                Text(exercise.name).font(.headline).lineLimit(2).minimumScaleFactor(0.7)
                Text("Set \(next.set + 1) of \(exercise.sets.count)").font(.caption2).foregroundStyle(.secondary)
                values(of: set, in: exercise)
                if let end = model.restEnds {
                    rest(until: end)
                } else {
                    Button("Done") { model.tick() }
                        .buttonStyle(.borderedProminent)
                        .handGestureShortcut(.primaryAction)
                }
            } else {
                Spacer()
                Text("All sets done").font(.headline)
                Button("Finish") { Task { await model.finish() } }
                    .buttonStyle(.borderedProminent)
                Spacer()
            }
        }
        .sheet(item: $editing) { field in
            if let next = session.next {
                let set = session.exercises[next.exercise].sets[next.set]
                ValueEditor(title: unit(of: field), value: shown(set.value(of: field) ?? 0, field), step: step(of: field)) {
                    model.adjust(field, to: stored($0, field))
                }
            }
        }
    }

    private func unit(of field: WatchField) -> String {
        switch field {
        case .weight: usesPounds ? "lb" : "kg"
        case .assistance: usesPounds ? "lb assist" : "kg assist"
        case .reps: "reps"
        case .seconds: "s"
        case .meters: "km"
        }
    }

    private func step(of field: WatchField) -> Double {
        switch field {
        case .weight, .assistance: usesPounds ? 5 : 2.5
        case .reps: 1
        case .seconds: 5
        case .meters: 0.1
        }
    }

    /// How many shown units make one stored unit (kg, meters, reps, seconds).
    private func scale(of field: WatchField) -> Double {
        switch field {
        case .weight, .assistance: usesPounds ? Self.poundsPerKilo : 1
        case .meters: 1 / Self.metersPerKilometer
        case .reps, .seconds: 1
        }
    }

    private func shown(_ value: Double, _ field: WatchField) -> Double {
        (value * scale(of: field) * 100).rounded() / 100
    }

    private func stored(_ value: Double, _ field: WatchField) -> Double {
        value / scale(of: field)
    }

    private func values(of set: WatchSet, in exercise: WatchExercise) -> some View {
        HStack {
            ForEach(exercise.fields(for: set)) { field in
                let number = set.value(of: field).map { shown($0, field).formatted() } ?? "–"
                Button("\(number) \(unit(of: field))") { editing = field }
            }
        }
        .font(.title3.bold())
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private func rest(until end: Date) -> some View {
        HStack {
            Text(timerInterval: Date.now...max(end, .now), countsDown: true)
                .font(.title2.bold())
                .monospacedDigit()
                .foregroundStyle(.tint)
            Spacer()
            Button("Skip") { model.startRest(seconds: 0) }
                .fixedSize()
        }
    }
}

/// A number changed with the Digital Crown.
private struct ValueEditor: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    @State var value: Double
    let step: Double
    let save: (Double) -> Void

    var body: some View {
        VStack {
            Text("\(value.formatted()) \(title)")
                .font(.title2.bold())
                .focusable()
                .digitalCrownRotation($value, from: 0, through: 1000, by: step,
                                      sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
            Button("Set") {
                save(value)
                dismiss()
            }
        }
    }
}

private struct ControlsView: View {
    @Environment(WatchModel.self) private var model
    @State private var confirmsDiscard = false

    var body: some View {
        ScrollView {
            VStack {
                Button("Finish workout") { Task { await model.finish() } }
                    .buttonStyle(.borderedProminent)
                Button("Undo last set") { model.undo() }
                    .disabled(model.session?.setsDone == 0)
                Button("Discard", role: .destructive) { confirmsDiscard = true }
            }
        }
        .confirmationDialog("Discard this workout?", isPresented: $confirmsDiscard) {
            Button("Discard", role: .destructive) { model.discard() }
        }
    }
}

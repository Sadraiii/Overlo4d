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
    @State private var editing: Edit?

    private enum Edit: String, Identifiable {
        case weight, reps
        var id: String { rawValue }
    }

    private static let poundsPerKilo = 2.2046226218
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
                values(of: set)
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
        .sheet(item: $editing) { edit in
            if let next = session.next {
                let set = session.exercises[next.exercise].sets[next.set]
                switch edit {
                case .weight:
                    ValueEditor(title: usesPounds ? "lb" : "kg", value: shown(set.weight ?? 0), step: usesPounds ? 5 : 2.5) {
                        model.adjust(weight: usesPounds ? $0 / Self.poundsPerKilo : $0)
                    }
                case .reps:
                    ValueEditor(title: "reps", value: Double(set.reps ?? 0), step: 1) { model.adjust(reps: Int($0)) }
                }
            }
        }
    }

    private func shown(_ kilograms: Double) -> Double {
        let value = usesPounds ? kilograms * Self.poundsPerKilo : kilograms
        return (value * 10).rounded() / 10
    }

    @ViewBuilder
    private func values(of set: WatchSet) -> some View {
        HStack {
            if let weight = set.weight {
                Button("\(shown(weight).formatted()) \(usesPounds ? "lb" : "kg")") { editing = .weight }
            }
            if let reps = set.reps {
                Button("\(reps) reps") { editing = .reps }
            }
            if let seconds = set.seconds {
                Text("\(seconds) s")
            }
        }
        .font(.title3.bold())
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

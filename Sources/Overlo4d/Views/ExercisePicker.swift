import Overlo4dCore
import Overlo4dKit
import SwiftUI

/// Searchable, multi-select list of exercises grouped by muscle.
struct ExercisePicker: View {
    @Environment(GymStore.self) private var gym
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Pick one exercise and close at once (used to replace an exercise).
    var single = false
    /// The exercise being replaced, to suggest stand-ins for it.
    var replacing: ExerciseDef?
    let onAdd: ([ExerciseDef]) -> Void

    @State private var search = ""
    @State private var selected: [UUID] = []
    @State private var showingCreate = false

    private var addTitle: String {
        if single { return "Replace" }
        return selected.count == 1 ? "Add 1 exercise" : "Add \(selected.count) exercises"
    }

    var body: some View {
        NavigationStack {
            ExerciseList(
                search: search,
                suggested: replacing.map { ExerciseSubstitutes.suggestions(for: $0, in: gym.exercises) } ?? []
            ) { exercise in
                Button {
                    if single {
                        onAdd([exercise])
                        dismiss()
                    } else if let index = selected.firstIndex(of: exercise.id) {
                        selected.remove(at: index)
                    } else {
                        selected.append(exercise.id)
                    }
                } label: {
                    HStack {
                        ExerciseLabel(exercise: exercise)
                        Spacer()
                        if let index = selected.firstIndex(of: exercise.id) {
                            Text("\(index + 1)")
                                .font(Typo.body(13, .bold))
                                .foregroundStyle(Theme.accentInk)
                                .frame(width: 26, height: 26)
                                .background(Theme.accent, in: .circle)
                                .transition(.pop(reduceMotion: reduceMotion))
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected.contains(exercise.id) ? .isSelected : [])
                .listRowBackground(selected.contains(exercise.id) ? Theme.accentSoft : Theme.card)
            }
            .animation(reduceMotion ? Motion.reduced : Motion.standard, value: selected)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search")
            .navigationTitle(single ? "Replace with" : "Add exercises")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("New exercise", systemImage: "plus") { showingCreate = true }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !selected.isEmpty {
                    Button(addTitle) {
                        onAdd(selected.compactMap(gym.exercise))
                        dismiss()
                    }
                    .buttonStyle(.bigPrimary)
                    .padding(16)
                    .transition(.rise(reduceMotion: reduceMotion))
                }
            }
            .sheet(isPresented: $showingCreate) {
                ExerciseEditor { exercise in selected.append(exercise.id) }
            }
        }
    }
}

/// Exercise list grouped by muscle, filtered by search text, muscle group and equipment.
/// Shared by the picker and the Exercises page.
struct ExerciseList<Row: View>: View {
    @Environment(GymStore.self) private var gym
    let search: String
    /// Shown above everything else while nothing narrows the list.
    var suggested: [ExerciseDef] = []
    @ViewBuilder let row: (ExerciseDef) -> Row

    @State private var group: MuscleGroup?
    @State private var equipment: Equipment?

    private static var recentLimit: Int { 8 }

    /// The exercises from the latest workouts, shown first while nothing narrows the list.
    private var isUnfiltered: Bool { ExerciseSearch.Query(search).isEmpty && group == nil && equipment == nil }

    private var recent: [ExerciseDef] {
        guard isUnfiltered else { return [] }
        var seen: Set<UUID> = []
        var found: [ExerciseDef] = []
        for exercise in gym.workouts.lazy.flatMap(\.exercises) {
            guard seen.insert(exercise.exerciseID).inserted, let def = gym.exercise(exercise.exerciseID) else { continue }
            found.append(def)
            if found.count == Self.recentLimit { break }
        }
        return found
    }

    private var filtered: [ExerciseDef] {
        let query = ExerciseSearch.Query(search)
        return gym.exercises
            .filter { exercise in
                (group == nil || exercise.muscle == group)
                    && (equipment == nil || exercise.equipment == equipment)
                    && (query.isEmpty || query.matches([exercise.name, exercise.muscle.label] + exercise.primary.map(\.label)))
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        let filtered = filtered
        let recent = recent
        List {
            Section {
                HStack(spacing: 8) {
                    FilterMenu(title: "Muscle", selection: $group, options: MuscleGroup.allCases) { $0.label }
                    FilterMenu(title: "Equipment", selection: $equipment, options: Equipment.allCases) { $0.label }
                    Spacer(minLength: 0)
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 2, trailing: 0))

            if isUnfiltered && !suggested.isEmpty {
                Section {
                    ForEach(suggested) { row($0) }
                } header: {
                    Text("Similar exercises").eyebrow(11)
                }
            }

            if !recent.isEmpty {
                Section {
                    ForEach(recent) { row($0) }
                } header: {
                    Text("Recent").eyebrow(11)
                }
            }

            ForEach(MuscleGroup.allCases) { muscle in
                let exercises = filtered.filter { $0.muscle == muscle }
                if !exercises.isEmpty {
                    Section {
                        ForEach(exercises) { row($0) }
                    } header: {
                        HStack(spacing: 6) {
                            Text(muscle.label).eyebrow(11)
                            Text("\(exercises.count)").font(Typo.body(11, .semibold)).foregroundStyle(Theme.ink3)
                        }
                    }
                }
            }
        }
        .screenBackground()
        .overlay {
            if filtered.isEmpty {
                if group != nil || equipment != nil {
                    ContentUnavailableView {
                        Label("No matches", systemImage: "line.3.horizontal.decrease")
                    } description: {
                        Text("No exercise fits these filters.")
                    } actions: {
                        Button("Clear filters") {
                            group = nil
                            equipment = nil
                        }
                        .buttonStyle(.smallOutline)
                    }
                } else if search.isEmpty {
                    ContentUnavailableView("No exercises", systemImage: "line.3.horizontal.decrease")
                } else {
                    ContentUnavailableView.search(text: search)
                }
            }
        }
    }
}

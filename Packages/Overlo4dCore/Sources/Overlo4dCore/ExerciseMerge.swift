import Foundation

/// Brings the built-in exercise library into the saved one at launch.
///
/// Every built-in carries a `libraryKey`: its lowercased name when it first shipped. When a built-in is
/// renamed, give it the old name as its `libraryKey`, so saved exercises keep their ID and history.
public enum ExerciseMerge {
    /// Kind changes that keep stored sets meaningful. (Weight → assistance is moved by the store on load.)
    public static func canChangeKind(from old: ExerciseKind, to new: ExerciseKind) -> Bool {
        (old == .duration && new == .distanceDuration) || (old == .weightReps && new == .assistedBodyweight)
    }

    /// Adds built-ins missing from `saved` and refreshes equipment, muscles, grip, force and key on the
    /// built-in ones. Saved exercises match by key, else by name, so those saved by earlier versions
    /// keep their IDs. A custom exercise with a built-in's name stands in for it, so the name never
    /// shows twice.
    public static func merge(builtIns: [ExerciseDef], into saved: [ExerciseDef]) -> [ExerciseDef] {
        var result = saved
        // Looked up once: the library is large, and this runs at every launch.
        let names = saved.map { $0.name.lowercased() }
        let ownBuiltIns = saved.indices.filter { !saved[$0].isCustom }
        let keyIndex = Dictionary(ownBuiltIns.compactMap { index in saved[index].libraryKey.map { ($0, index) } }, uniquingKeysWith: { first, _ in first })
        let builtInIndex = Dictionary(ownBuiltIns.map { (names[$0], $0) }, uniquingKeysWith: { first, _ in first })
        let anyIndex = Dictionary(saved.indices.map { (names[$0], $0) }, uniquingKeysWith: { first, _ in first })
        for builtIn in builtIns {
            let name = builtIn.name.lowercased()
            let key = builtIn.libraryKey ?? name
            if let index = keyIndex[key] ?? builtInIndex[name] {
                result[index].name = builtIn.name
                result[index].libraryKey = key
                result[index].equipment = builtIn.equipment
                result[index].primaryMuscles = builtIn.primaryMuscles
                result[index].secondaryMuscles = builtIn.secondaryMuscles
                result[index].tertiaryMuscles = builtIn.tertiaryMuscles
                result[index].grip = builtIn.grip
                result[index].force = builtIn.force
                if canChangeKind(from: result[index].kind, to: builtIn.kind) {
                    result[index].kind = builtIn.kind
                }
            } else if let index = anyIndex[name] {
                // A custom one with no muscles yet (added by an import or a program) borrows them. Its
                // kind stays, so the sets logged with it keep their meaning.
                if result[index].muscle == .other, (result[index].primaryMuscles ?? []).isEmpty {
                    result[index].muscle = builtIn.muscle
                    result[index].equipment = builtIn.equipment
                    result[index].primaryMuscles = builtIn.primaryMuscles
                    result[index].secondaryMuscles = builtIn.secondaryMuscles
                    result[index].tertiaryMuscles = builtIn.tertiaryMuscles
                    result[index].grip = builtIn.grip
                    result[index].force = builtIn.force
                }
            } else {
                var added = builtIn
                added.libraryKey = key
                result.append(added)
            }
        }
        return result
    }
}

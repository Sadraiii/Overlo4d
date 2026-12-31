import Overlo4dCore
import Overlo4dKit
import Overlo4dPlayer
import SwiftUI

/// Which side of the body a figure shows.
enum AnatomySides: Sendable {
    case both, front, back
}

// MARK: - Names

extension Muscle {
    /// The muscles a written name stands for, e.g. "front-deltoids" → front delts, "shoulders" → all
    /// three delt heads. Case, spaces, dashes and underscores don't matter. Empty when unknown.
    static func named(_ name: String) -> [Muscle] {
        let key = name.lowercased().filter { $0.isLetter }
        if let muscle = allCases.first(where: { $0.rawValue.lowercased() == key }) { return [muscle] }
        return aliases[key] ?? []
    }

    private static let aliases: [String: [Muscle]] = {
        let table: [([String], [Muscle])] = [
            (["chest", "pecs", "pectorals", "pectoralis", "pectoralismajor"], [.chest]),
            (["frontdeltoids", "frontdeltoid", "frontdelt", "anteriordeltoid", "anteriordeltoids", "anteriordelts"], [.frontDelts]),
            (["sidedeltoids", "sidedeltoid", "sidedelt", "lateraldeltoid", "lateraldeltoids", "lateraldelts", "middeltoid", "middelts"], [.sideDelts]),
            (["reardeltoids", "reardeltoid", "reardelt", "posteriordeltoid", "posteriordeltoids", "posteriordelts"], [.rearDelts]),
            (["shoulders", "shoulder", "deltoids", "deltoid", "delts"], [.frontDelts, .sideDelts, .rearDelts]),
            (["bicep", "biceps", "bicepsbrachii", "brachialis"], [.biceps]),
            (["tricep", "triceps", "tricepsbrachii"], [.triceps]),
            (["forearm", "forearms", "grip", "brachioradialis"], [.forearms]),
            (["abs", "abdominals", "abdominal", "rectusabdominis"], [.abs]),
            (["oblique", "obliques"], [.obliques]),
            (["core"], [.abs, .obliques]),
            (["trap", "traps", "trapezius", "neck"], [.traps]),
            (["upperback", "midback", "middleback", "rhomboids", "rhomboid"], [.upperBack]),
            (["lat", "lats", "latissimus", "latissimusdorsi"], [.lats]),
            (["lowerback", "erectors", "erectorspinae", "spinalerectors"], [.lowerBack]),
            (["back"], [.lats, .upperBack]),
            (["glute", "glutes", "gluteus", "gluteusmaximus", "butt"], [.glutes]),
            (["quad", "quads", "quadriceps", "quadricep"], [.quads]),
            (["hamstring", "hamstrings", "hams"], [.hamstrings]),
            (["adductor", "adductors", "innerthigh", "innerthighs"], [.adductors]),
            (["calf", "calves", "gastrocnemius", "soleus"], [.calves]),
        ]
        var result: [String: [Muscle]] = [:]
        for (names, muscles) in table {
            for name in names { result[name] = muscles }
        }
        return result
    }()

    /// Reads saved names too, and names written another way that stand for one muscle
    /// ("front-deltoids", "quadriceps"), so imported or coach-written exercises decode.
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let name = try container.decode(String.self)
        if let muscle = Muscle(rawValue: name) {
            self = muscle
        } else if let only = Muscle.named(name).first, Muscle.named(name).count == 1 {
            self = only
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unknown muscle \(name)")
        }
    }
}

// MARK: - Focus

/// Where a compact figure should look: the side of the body that shows most of the trained muscles,
/// and the slice of it around the primary ones.
struct MuscleFocus: Equatable {
    let sides: AnatomySides
    let window: ClosedRange<Double>?

    /// The smallest slice shown, so there's always enough body around the muscle to place it.
    private static let minimumSpan = 200.0
    private static let margin = 16.0

    init(primary: [Muscle], secondary: [Muscle]) {
        // The primary muscles alone pick the side: a secondary chest must not turn a dip made for the
        // triceps to the front. A tie (side delts look the same from both) stays on the front.
        let leading = primary.isEmpty ? secondary : primary
        guard !leading.isEmpty else {
            sides = .front
            window = nil
            return
        }
        let front = leading.reduce(0) { $0 + Self.area(of: $1, in: Self.frontAreas) }
        let back = leading.reduce(0) { $0 + Self.area(of: $1, in: Self.backAreas) }
        let useBack = back > front
        sides = useBack ? .back : .front

        let bounds = useBack ? Self.backBounds : Self.frontBounds
        // Frame the primary muscles on this side, else the secondary ones.
        let onSide = primary.compactMap { bounds[$0] }
        let rects = onSide.isEmpty ? secondary.compactMap { bounds[$0] } : onSide
        guard let first = rects.first else {
            window = nil
            return
        }
        let union = rects.dropFirst().reduce(first) { $0.union($1) }
        let span = max(Double(union.height) + Self.margin * 2, Self.minimumSpan)
        let total = AnatomyShapes.height + 6
        if span >= total - 1 {
            window = nil
        } else {
            let top = min(max(Double(union.midY) - span / 2, -3), AnatomyShapes.height + 3 - span)
            window = top...(top + span)
        }
    }

    init(_ exercise: ExerciseDef) {
        self.init(primary: exercise.primary, secondary: exercise.secondary)
    }

    private static func area(of muscle: Muscle, in areas: [Muscle: Double]) -> Double {
        areas[muscle] ?? 0
    }

    /// Summed region by region: one box around a left and right pair would count the body between
    /// them and make muscles far apart, such as the forearms, look big.
    private static func areas(_ regions: [FigureRegion]) -> [Muscle: Double] {
        var result: [Muscle: Double] = [:]
        for region in regions where !region.detail {
            guard let muscle = region.muscle else { continue }
            result[muscle, default: 0] += Double(region.bounds.width * region.bounds.height)
        }
        return result
    }

    private static func bounds(_ regions: [FigureRegion]) -> [Muscle: CGRect] {
        var result: [Muscle: CGRect] = [:]
        for region in regions where !region.detail {
            guard let muscle = region.muscle else { continue }
            let rect = region.bounds
            result[muscle] = result[muscle].map { $0.union(rect) } ?? rect
        }
        return result
    }

    private static let frontBounds = bounds(Figure.front)
    private static let backBounds = bounds(Figure.back)
    private static let frontAreas = areas(Figure.front)
    private static let backAreas = areas(Figure.back)
}

// MARK: - Views

/// Compact muscle figure for lists: the side of the body that's trained, zoomed in on the primary
/// muscles. Primary muscles in the accent, secondary in a lighter shade, the rest neutral.
struct MuscleThumbnail: View {
    let primary: [Muscle]
    let secondary: [Muscle]
    var size: CGFloat = 44
    /// Shown instead of a figure with nothing lit up.
    var fallbackSymbol = "figure.strengthtraining.traditional"

    init(primary: [Muscle], secondary: [Muscle], size: CGFloat = 44) {
        self.primary = primary
        self.secondary = secondary
        self.size = size
    }

    init(exercise: ExerciseDef?, size: CGFloat = 44) {
        self.init(primary: exercise?.primary ?? [], secondary: exercise?.secondary ?? [], size: size)
        if exercise?.muscle == .cardio { fallbackSymbol = "figure.run" }
    }

    var body: some View {
        content
            .frame(width: size, height: size)
            .background(Theme.fill, in: .rect(cornerRadius: size * 0.28))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var content: some View {
        if primary.isEmpty && secondary.isEmpty {
            Image(systemName: fallbackSymbol)
                .font(.system(size: size * 0.45))
                .foregroundStyle(Theme.ink3)
        } else {
            let focus = MuscleFocus(primary: primary, secondary: secondary)
            AnatomyFigure(
                primary: Set(primary),
                secondary: Set(secondary),
                sides: focus.sides,
                window: focus.window
            )
            .padding(size * 0.08)
        }
    }
}

/// "Chest · Front delts, Triceps": the primary muscles in strong text, then the secondary ones
/// lighter, so a list row says what an exercise trains without a legend.
struct MuscleSummaryText: View {
    let exercise: ExerciseDef
    var size: CGFloat = 13

    var body: some View {
        let primary = exercise.primary.isEmpty ? exercise.muscle.label : exercise.primary.map(\.label).joined(separator: ", ")
        let secondary = exercise.secondary.map(\.label).joined(separator: ", ")
        let strong = Text(primary).font(Typo.body(size, .semibold)).foregroundStyle(Theme.ink2)
        let light = Text(secondary.isEmpty ? "" : "  ·  \(secondary)").font(Typo.body(size)).foregroundStyle(Theme.ink3)
        return Text("\(strong)\(light)")
            .lineLimit(1)
            .accessibilityLabel(MuscleSummaryText.spoken(exercise))
    }

    static func spoken(_ exercise: ExerciseDef) -> String {
        let primary = exercise.primary.isEmpty ? exercise.muscle.label : exercise.primary.map(\.label).joined(separator: ", ")
        guard !exercise.secondary.isEmpty else { return "Trains \(primary)" }
        return "Trains \(primary). Also works \(exercise.secondary.map(\.label).joined(separator: ", "))"
    }
}

/// The exercise screen's answer to "what does this train?": the demo's body from the front and back
/// with the muscles lit up, the names underneath, then grip and force. Tapping a muscle on the body
/// or its name shows that one alone.
struct MuscleTargetsCard: View {
    let exercise: ExerciseDef

    @Environment(\.horizontalSizeClass) private var sizeClass
    @AppStorage(Demo3D.bodyKey) private var preferredBody = Demo3DSex.male.rawValue
    @State private var focused: Muscle?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("What it trains").font(Typo.title(18)).foregroundStyle(Theme.ink)

            if roles.isEmpty {
                // A blank body says nothing, so leave the figure out.
                Text(exercise.isCustom ? "No muscles picked. Edit the exercise to add them." : "No muscles listed.")
                    .font(Typo.body(14))
                    .foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
                tags
            } else if sizeClass == .regular {
                HStack(alignment: .center, spacing: 28) {
                    figure.frame(maxWidth: 380)
                    details.frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                figure
                details
            }
        }
        .sensoryFeedback(.selection, trigger: focused)
        .accessibilityElement(children: .contain)
    }

    /// Each trained muscle's strongest role.
    private var roles: [Muscle: MuscleRole] {
        var roles: [Muscle: MuscleRole] = [:]
        for (role, muscles) in [(MuscleRole.tertiary, exercise.tertiary), (.secondary, exercise.secondary), (.primary, exercise.primary)] {
            for muscle in muscles { roles[muscle] = role }
        }
        return roles
    }

    private var figure: some View {
        let shown = focused.flatMap { muscle in roles[muscle].map { [muscle: $0] } } ?? roles
        return Group {
            if let library = MuscleBodyLibrary.bundled {
                MuscleBodyFigure(library: library, roles: shown, sex: preferredBody) { muscle in
                    // Muscles the exercise doesn't train have nothing to show.
                    focus(muscle.flatMap { roles[$0] == nil ? nil : $0 })
                }
            } else {
                AnatomyFigure(
                    primary: Set(exercise.primary),
                    secondary: Set(exercise.secondary),
                    tertiary: Set(exercise.tertiary),
                    selected: focused,
                    labels: true
                )
                .frame(height: 260)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Theme.fill, in: .rect(cornerRadius: 16))
        .accessibilityElement()
        .accessibilityLabel("Body figure. \(MuscleSummaryText.spoken(exercise)).")
    }

    private func focus(_ muscle: Muscle?) {
        Motion.animate { focused = focused == muscle ? nil : muscle }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            roleRow(.primary, "Primary", exercise.primary)
            roleRow(.secondary, "Secondary", exercise.secondary)
            roleRow(.tertiary, "Stabilisers", exercise.tertiary)
            tags
        }
    }

    @ViewBuilder
    private var tags: some View {
        if exercise.grip != nil || exercise.force != nil {
            HStack(spacing: 8) {
                if let grip = exercise.grip {
                    tag("\(grip.label) grip", symbol: "hand.raised.fill")
                }
                if let force = exercise.force {
                    tag(force.label, symbol: force.symbol)
                }
            }
        }
    }

    @ViewBuilder
    private func roleRow(_ role: MuscleRole, _ title: String, _ muscles: [Muscle]) -> some View {
        if !muscles.isEmpty {
            VStack(alignment: .leading, spacing: 7) {
                Text(title).font(Typo.body(12.5, .medium)).foregroundStyle(Theme.ink3)
                FlowLayout(spacing: 6) {
                    ForEach(muscles) { muscle in
                        Button { focus(muscle) } label: {
                            MuscleChip(muscle: muscle, role: role, isFocused: focused == muscle)
                        }
                        .buttonStyle(.pressable)
                        .accessibilityLabel("\(muscle.label), \(title.lowercased())")
                        .accessibilityHint("Shows only this muscle on the body")
                        .accessibilityAddTraits(focused == muscle ? .isSelected : [])
                    }
                }
            }
        }
    }

    private func tag(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(Typo.body(12.5, .semibold))
            .foregroundStyle(Theme.ink2)
            .padding(.horizontal, 10)
            .frame(minHeight: 28)
            .background(Theme.fill, in: .capsule)
    }
}

/// A muscle name with a dot in the colour the body uses for its role.
struct MuscleChip: View {
    let muscle: Muscle
    let role: MuscleRole
    var isFocused = false

    var body: some View {
        HStack(spacing: 7) {
            Circle().fill(role.bodyColor).frame(width: 10, height: 10)
            Text(muscle.label)
                .font(Typo.body(14, .semibold))
                .foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 12)
        .frame(minHeight: 34)
        .background(Theme.fill, in: .capsule)
        .overlay(Capsule().strokeBorder(isFocused ? Theme.ink : .clear, lineWidth: 1.5))
    }
}

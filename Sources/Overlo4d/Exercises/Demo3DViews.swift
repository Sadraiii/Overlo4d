import Overlo4dCore
import Overlo4dKit
import Overlo4dPlayer
import SwiftUI

/// Which 3D data the app was built with.
enum Demo3D {
    /// The setting holding the preferred body.
    static let bodyKey = "exerciseDemo.body"

    /// The bodies in the bundled data; empty when the app was built without it.
    static let bodies: [Demo3DSex] = {
        guard let library = Demo3DLibrary.bundled, let exercises = try? library.exercises() else { return [] }
        return Demo3DSex.allCases.filter { sex in exercises.contains { library.has($0.id, sex: sex) } }
    }()

    /// The clip to show for an exercise, on the preferred body or else whichever has it. Nil for no demo.
    static func clip(for exercise: ExerciseDef, preferred: String) -> (id: String, sex: Demo3DSex)? {
        // Only built-in exercises: a custom one may share a name and mean another movement.
        guard !exercise.isCustom, let library = Demo3DLibrary.bundled, let id = Demo3DCatalog.id(for: exercise.name) else { return nil }
        let bodies = [Demo3DSex(rawValue: preferred)].compactMap { $0 } + Demo3DSex.allCases
        return bodies.first { library.has(id, sex: $0) }.map { (id, $0) }
    }
}

/// The 3D demo on the demo card: the player with its playback controls and the common mistakes.
struct Demo3DStage: View {
    let id: String
    let sex: Demo3DSex
    let name: String
    let height: CGFloat

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Nil until the button is used: it then plays unless Reduce Motion is on.
    @State private var playing: Bool?
    @State private var attempt = 0

    private var isPlaying: Bool { playing ?? !reduceMotion }

    var body: some View {
        // The player takes its muscle colour once, when it loads, so a new accent or appearance
        // loads it again. A fixed light or dark colour, as the player can't resolve a dynamic one
        // before it's on screen.
        let accent = Theme.accentChoice
        if let library = Demo3DLibrary.bundled, let exercise = library.exercise(id: id) {
            Demo3DScene(
                exercise: exercise, sex: sex, library: library, name: name, height: height,
                theme: colorScheme == .dark ? .wellDark : .well,
                accent: colorScheme == .dark ? accent.darkColor : accent.lightColor,
                playing: Binding(get: { isPlaying }, set: { playing = $0 }),
                retry: { attempt += 1 }
            )
            .id("\(id)-\(sex.rawValue)-\(accent.rawValue)-\(colorScheme == .dark)-\(attempt)")
        }
    }
}

/// One load of the player, with what belongs to it: loading, failure and what is being looked at.
private struct Demo3DScene: View {
    let exercise: Demo3DExercise
    let sex: Demo3DSex
    let library: Demo3DLibrary
    let name: String
    let height: CGFloat
    let theme: Demo3DTheme
    let accent: Color
    @Binding var playing: Bool
    let retry: () -> Void

    @State private var ready = false
    @State private var failure: String?
    @State private var inspection = FormInspection()
    @State private var showsHint = true
    @State private var speed = 1.0
    /// The frame on screen while paused.
    @State private var frame = 0

    private var mistake: Demo3DExercise.Mistake? {
        exercise.mistakes.first { $0.id == inspection.mistakeID }
    }

    /// Body taps on the player come through here, like the muscle chips.
    private var focusedMuscle: Binding<Int> {
        Binding(get: { inspection.focusedMuscle }, set: { inspection.focus(muscle: $0) })
    }

    var body: some View {
        VStack(spacing: 8) {
            stage
                .frame(height: height)
                .clipShape(.rect(cornerRadius: 16))
            if ready && !playing { scrubber }
            if ready && failure == nil {
                FormInspectionPanel(exercise: exercise, inspection: $inspection)
                    .padding(.top, 4)
            }
        }
        .sensoryFeedback(.selection, trigger: inspection)
        .task(id: ready) {
            guard ready else { return }
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            Motion.animate { showsHint = false }
        }
    }

    private var stage: some View {
        ZStack {
            if let failure {
                DemoFailure(detail: failure, retry: retry)
            } else {
                Demo3DPlayer(
                    exercise, sex: sex, library: library, playing: playing, mistake: mistake, wrong: inspection.showsWrongForm,
                    theme: theme, accent: accent, speed: speed, frame: $frame, muscle: focusedMuscle,
                    onReady: { Motion.animate { ready = true } },
                    onError: { failure = $0.localizedDescription }
                )
                .accessibilityElement()
                .accessibilityLabel("3D demo of \(name)")

                if ready {
                    controls
                } else {
                    DemoLoading().background(Theme.fill)
                }
            }
        }
        .background(Theme.fill.opacity(0.6))
    }

    /// Moves through the rep, one frame at a time with the buttons.
    private var scrubber: some View {
        let last = max(exercise.frames - 1, 1)
        return HStack(spacing: 8) {
            stepButton("backward.frame.fill", "Previous frame") { frame = (frame + last) % (last + 1) }
            Slider(value: Binding(get: { Double(frame) }, set: { frame = Int($0.rounded()) }), in: 0...Double(last))
                .accessibilityLabel("Position in the movement")
            stepButton("forward.frame.fill", "Next frame") { frame = (frame + 1) % (last + 1) }
        }
    }

    private func stepButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44)
                .background(Theme.fill, in: .circle)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(label)
    }

    private var muscleMenu: some View {
        Menu {
            Picker("Muscle", selection: focusedMuscle) {
                Text("All muscles").tag(0)
                // The player counts muscles from 1, in the order of the list.
                ForEach(Array(exercise.muscles.enumerated()), id: \.offset) { index, muscle in
                    Text(muscle.name).tag(index + 1)
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(focusedMuscleName ?? "All muscles")
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                    .accessibilityHidden(true)
            }
            .modifier(StageControl())
        }
        .accessibilityLabel("Muscle shown")
        .accessibilityValue(focusedMuscleName ?? "All muscles")
    }

    private var focusedMuscleName: String? {
        let index = inspection.focusedMuscle - 1
        return exercise.muscles.indices.contains(index) ? exercise.muscles[index].name : nil
    }

    private var speedMenu: some View {
        Menu {
            Picker("Speed", selection: $speed) {
                ForEach([0.25, 0.5, 1], id: \.self) { Text(Self.speedLabel($0)).tag($0) }
            }
        } label: {
            Text(Self.speedLabel(speed)).modifier(StageControl())
        }
        .accessibilityLabel("Speed \(Self.speedLabel(speed))")
    }

    private static func speedLabel(_ speed: Double) -> String {
        "\(speed.formatted())×"
    }

    private var controls: some View {
        VStack {
            if showsHint {
                Text("Drag to turn, pinch to zoom")
                    .font(Typo.body(12, .medium))
                    .foregroundStyle(Theme.ink3)
                    .allowsHitTesting(false)
            }
            Spacer()
            HStack(spacing: 8) {
                if !exercise.muscles.isEmpty { muscleMenu }
                Spacer(minLength: 0)
                speedMenu
                Button { playing.toggle() } label: {
                    Image(systemName: playing ? "pause.fill" : "play.fill")
                        .modifier(StageControl())
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(playing ? "Pause" : "Play")
            }
        }
        .padding(10)
    }
}

/// A small capsule over the 3D stage. It takes touches over 44 points.
private struct StageControl: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(Typo.body(12.5, .semibold))
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 11)
            .frame(minWidth: 34, minHeight: 34)
            .background(Theme.card, in: .capsule)
            .contentShape(.interaction, Rectangle().inset(by: -5))
    }
}

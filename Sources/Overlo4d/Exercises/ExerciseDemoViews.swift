import Overlo4dCore
import Overlo4dKit
import Overlo4dPlayer
import SwiftUI

/// "How to do it": the 3D demo on the exercise screen and the live workout sheet. The card is left out
/// for an exercise without a demo. What the exercise trains is the job of MuscleTargetsCard, not this one.
struct ExerciseDemoCard: View {
    let exercise: ExerciseDef
    /// Stage height; nil picks one for the screen width.
    var height: CGFloat?

    @AppStorage(Demo3D.bodyKey) private var preferredBody = Demo3DSex.male.rawValue
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var stageHeight: CGFloat { height ?? (sizeClass == .regular ? 380 : 260) }

    var body: some View {
        if let clip = Demo3D.clip(for: exercise, preferred: preferredBody) {
            VStack(alignment: .leading, spacing: 12) {
                Text("How to do it").font(Typo.title(18)).foregroundStyle(Theme.ink)
                Demo3DStage(id: clip.id, sex: clip.sex, name: exercise.name, height: stageHeight)
            }
            .card()
        }
    }
}

/// Spinner with a caption, shown while the demo loads.
struct DemoLoading: View {
    var body: some View {
        VStack(spacing: 10) {
            ProgressView()
            Text("Loading demo…").font(Typo.body(12.5)).foregroundStyle(Theme.ink3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Error state on the demo stage: an icon, a line, what went wrong and a way to try again.
struct DemoFailure: View {
    let detail: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.ink3)
            Text("Couldn't load the 3D demo")
                .font(Typo.body(15, .semibold))
                .foregroundStyle(Theme.ink)
            Text(detail)
                .font(Typo.body(12.5))
                .foregroundStyle(Theme.ink3)
                .lineLimit(3)
            Button("Try again", action: retry)
                .buttonStyle(.smallPrimary)
                .padding(.top, 4)
        }
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// Live workout: the demo and the muscles worked in a sheet, opened from the exercise badge.
struct ExerciseDemoSheet: View {
    @Environment(\.dismiss) private var dismiss
    let exercise: ExerciseDef
    @State private var detent = PresentationDetent.medium

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ExerciseDemoCard(exercise: exercise, height: 340)
                    MuscleTargetsCard(exercise: exercise).card()
                }
                .padding(16)
            }
            .screenBackground()
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large], selection: $detent)
        // Dragging on the 3D body turns it, so give it the whole screen: less to scroll.
        .onAppear {
            let preferred = UserDefaults.standard.string(forKey: Demo3D.bodyKey) ?? ""
            if Demo3D.clip(for: exercise, preferred: preferred) != nil { detent = .large }
        }
    }
}

/// Which body the 3D demos use, in Settings. Left out when the app carries only one.
struct ExerciseDemoSettingsSection: View {
    @AppStorage(Demo3D.bodyKey) private var preferredBody = Demo3DSex.male.rawValue

    var body: some View {
        if Demo3D.bodies.count > 1 {
            VStack(alignment: .leading, spacing: 12) {
                Text("Exercise demos").eyebrow(11.5)
                HStack {
                    Text("3D body").font(Typo.body(15, .semibold))
                    Spacer()
                    Picker("3D body", selection: $preferredBody) {
                        ForEach(Demo3D.bodies, id: \.rawValue) { Text($0.rawValue.capitalized).tag($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .fixedSize()
                }
                .card(padding: 14, cornerRadius: 18)
            }
        }
    }
}

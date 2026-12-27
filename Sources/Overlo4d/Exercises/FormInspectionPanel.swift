import Overlo4dCore
import Overlo4dKit
import Overlo4dPlayer
import SwiftUI

/// The choices under the 3D player: good form, or one of the common mistakes and its fix.
struct FormInspectionPanel: View {
    let exercise: Demo3DExercise
    @Binding var inspection: FormInspection

    var body: some View {
        if let first = exercise.mistakes.first {
            VStack(alignment: .leading, spacing: 10) {
                Picker("Form", selection: showsMistakes(first: first.id)) {
                    Text("Good form").tag(false)
                    Text("Common mistakes").tag(true)
                }
                .pickerStyle(.segmented)

                if let selected = inspection.mistakeID {
                    FlowLayout(spacing: 6) {
                        ForEach(exercise.mistakes) { mistake in
                            FormChip(title: mistake.label, isOn: selected == mistake.id) {
                                inspection.showMistake(mistake.id)
                            }
                        }
                    }
                    Toggle("Show the fix", isOn: showsFix)
                        .font(Typo.body(14, .semibold))
                        .foregroundStyle(Theme.ink)
                }
            }
        }
    }

    private func showsMistakes(first: String) -> Binding<Bool> {
        Binding(
            get: { inspection.mistakeID != nil },
            set: { if $0 { inspection.showMistake(first) } else { inspection.showGoodForm() } }
        )
    }

    private var showsFix: Binding<Bool> {
        Binding(
            get: { !inspection.showsWrongForm },
            set: { fix in
                if fix {
                    inspection.showFix()
                } else if let id = inspection.mistakeID {
                    inspection.showMistake(id)
                }
            }
        )
    }
}

/// A choice capsule in the style of the exercise list's filters.
private struct FormChip: View {
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Typo.body(13.5, .semibold))
                .multilineTextAlignment(.leading)
                .foregroundStyle(isOn ? Theme.paper : Theme.ink)
                .padding(.horizontal, 13)
                .frame(minHeight: 34)
                .background(isOn ? Theme.ink : Theme.card, in: .capsule)
                .overlay(Capsule().strokeBorder(isOn ? .clear : Theme.line2, lineWidth: 1))
                .contentShape(.interaction, Rectangle().inset(by: -5))
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

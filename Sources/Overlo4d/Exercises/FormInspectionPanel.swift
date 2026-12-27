import Overlo4dCore
import Overlo4dKit
import Overlo4dPlayer
import SwiftUI

/// The choices under the 3D player: correct form or one of the common mistakes, and which worked
/// muscle to single out.
struct FormInspectionPanel: View {
    let exercise: Demo3DExercise
    @Binding var inspection: FormInspection

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !exercise.mistakes.isEmpty { form }
            if !exercise.muscles.isEmpty { muscles }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                InspectionChip(
                    "Correct form", symbol: "checkmark.circle.fill", symbolColor: Theme.good,
                    isSelected: !inspection.showsWrongForm
                ) { inspection.showCorrectForm() }
                InspectionChip(
                    "Wrong form", symbol: "exclamationmark.triangle.fill", symbolColor: Theme.hot,
                    isSelected: inspection.showsWrongForm
                ) { inspection.showWrongForm(firstMistakeID: exercise.mistakes.first?.id) }
            }
            Text("Common mistakes").eyebrow()
            FlowLayout(spacing: 6) {
                ForEach(exercise.mistakes) { mistake in
                    InspectionChip(mistake.label, isSelected: inspection.mistakeID == mistake.id) {
                        inspection.toggleMistake(mistake.id)
                    }
                }
            }
        }
    }

    private var muscles: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Focus on a muscle").eyebrow()
            FlowLayout(spacing: 6) {
                // The player counts muscles from 1, in the order of the list.
                ForEach(Array(exercise.muscles.enumerated()), id: \.offset) { index, muscle in
                    InspectionChip(muscle.name, isSelected: inspection.focusedMuscle == index + 1) {
                        inspection.toggleMuscle(index + 1)
                    }
                }
            }
        }
    }
}

private struct InspectionChip: View {
    let title: String
    let symbol: String?
    let symbolColor: Color
    let isSelected: Bool
    let action: () -> Void

    init(_ title: String, symbol: String? = nil, symbolColor: Color = Theme.ink, isSelected: Bool,
         action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.symbolColor = symbolColor
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol {
                    Image(systemName: symbol)
                        .foregroundStyle(isSelected ? Theme.accentInk : symbolColor)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .multilineTextAlignment(.leading)
            }
            .font(Typo.body(13.5, .semibold))
            .foregroundStyle(isSelected ? Theme.accentInk : Theme.ink)
            .padding(.horizontal, 13)
            .frame(minHeight: 44)
            .background(isSelected ? Theme.accent : Theme.fill, in: .capsule)
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

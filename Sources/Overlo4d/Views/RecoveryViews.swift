import Overlo4dCore
import Overlo4dKit
import SwiftUI

struct RecoveryRoute: Hashable {}

/// Recovery shading shared by the Home card and the full screen.
enum RecoveryStyle {
    /// How far the orange may pale. Any paler and an almost recovered muscle looks untrained.
    private static let palest = 0.35

    /// Green pushed away from the card colour, so ready and recovering differ in lightness as well
    /// as hue and stay apart with red-green colour blindness.
    static let ready = Theme.good.mix(with: Theme.ink, by: 0.4)

    /// Orange while recovering, strongest just after training.
    static func recovering(progress: Double) -> Color {
        Theme.hot.mix(with: Theme.card, by: palest * progress)
    }

    static func color(_ status: Recovery.Status) -> Color {
        status.isReady ? ready : recovering(progress: status.progress)
    }

    static func shades(_ statuses: [Muscle: Recovery.Status]) -> [Muscle: Color] {
        statuses.mapValues(color)
    }

    /// "Ready", "in 5 h" or "Sat 18:00".
    static func readyText(_ status: Recovery.Status, now: Date = .now) -> String {
        if status.isReady { return "Ready" }
        let hours = status.readyAt.timeIntervalSince(now) / 3600
        if hours < 1 { return "In under an hour" }
        if hours < 12 { return "In \(Int(hours.rounded(.up))) h" }
        return status.readyAt.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }

    /// Splits the muscle groups into those worth training today and those with a muscle still recovering.
    static func readyGroups(_ statuses: [Muscle: Recovery.Status]) -> (ready: [MuscleGroup], recovering: [MuscleGroup]) {
        let groups: [MuscleGroup] = [.chest, .back, .shoulders, .biceps, .triceps, .legs, .glutes, .core]
        let recovering = groups.filter { group in
            // Forearms are filed under Biceps but work in most pulls, so they don't rest the group.
            statuses.contains { $0.key != .forearms && $0.key.group == group && !$0.value.isReady }
        }
        return (groups.filter { !recovering.contains($0) }, recovering)
    }
}

/// Home card: which muscles are still recovering and what's ready to train.
struct RecoveryCard: View {
    @Environment(GymStore.self) private var gym

    var body: some View {
        if !gym.recovery().isEmpty {
            // Muscles become ready while Home stays open.
            TimelineView(.everyMinute) { _ in
                link(gym.recovery())
            }
        }
    }

    private func link(_ statuses: [Muscle: Recovery.Status]) -> some View {
        let groups = RecoveryStyle.readyGroups(statuses)
        return NavigationLink(value: RecoveryRoute()) {
            HStack(alignment: .center, spacing: 14) {
                AnatomyFigure(shades: RecoveryStyle.shades(statuses))
                    .frame(width: 92, height: 96)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Recovery").eyebrow()
                    Text(headline(groups))
                        .font(Typo.title(17))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    if !groups.recovering.isEmpty {
                        HStack(spacing: 5) {
                            Circle().fill(Theme.hot).frame(width: 7, height: 7)
                            Text("Resting: \(Self.list(groups.recovering))")
                                .font(Typo.body(13))
                                .foregroundStyle(Theme.ink2)
                                .lineLimit(2)
                        }
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").accessibilityHidden(true)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.ink3)
            }
            .card(padding: 14, cornerRadius: 20)
            .contentShape(.rect)
        }
        .buttonStyle(.pressable)
    }

    private func headline(_ groups: (ready: [MuscleGroup], recovering: [MuscleGroup])) -> String {
        if groups.recovering.isEmpty { return "All rested" }
        return groups.ready.isEmpty ? "All resting" : "Ready: \(Self.list(groups.ready))"
    }

    static func list(_ groups: [MuscleGroup]) -> String {
        groups.map(\.label).joined(separator: ", ")
    }
}

/// Every muscle trained in the last week, with how far along its recovery is.
struct RecoveryView: View {
    @Environment(GymStore.self) private var gym
    @State private var selected: Muscle?

    var body: some View {
        TimelineView(.everyMinute) { _ in
            // The timeline's date is its last tick, which would hide a workout finished since then
            // as being in the future, so it only triggers the redraw.
            let now = Date.now
            let statuses = gym.recovery(now: now)
            let sorted = statuses.values.sorted { ($0.isReady ? 1 : 0, $0.readyAt) < ($1.isReady ? 1 : 0, $1.readyAt) }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(spacing: 14) {
                        AnatomyFigure(shades: RecoveryStyle.shades(statuses), selected: selected, onTap: { muscle in
                            toggle(muscle)
                        }, labels: true)
                        .frame(height: 260)
                        .frame(maxWidth: .infinity)
                        .sensoryFeedback(.selection, trigger: selected)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(figureSummary(sorted))

                        inspection(statuses, now: now)

                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 12) {
                                trainedLegend
                                restedLegend
                            }
                            VStack(spacing: 6) {
                                HStack(spacing: 12) { trainedLegend }
                                HStack(spacing: 12) { restedLegend }
                            }
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    }
                    .card()

                    if sorted.isEmpty {
                        Text("Nothing trained in the last 7 days, so everything is rested.")
                            .font(Typo.body(15))
                            .foregroundStyle(Theme.ink2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .card()
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(sorted.enumerated()), id: \.element.muscle) { index, status in
                                if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                                if let muscle = Muscle(rawValue: status.muscle) {
                                    row(muscle, status, now: now)
                                }
                            }
                        }
                        // Keeps the selected row's highlight inside the card's corners.
                        .clipShape(.rect(cornerRadius: 20))
                        .card(padding: 0, cornerRadius: 20)
                    }

                    Text("A rough guide: a muscle needs about a day to recover, plus about 6 hours for each hard set, up to 3 days. Sleep, food and how hard the sets were all change this.")
                        .font(Typo.body(12.5))
                        .foregroundStyle(Theme.ink3)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .screenBackground()
        .navigationTitle("Recovery")
    }

    private func toggle(_ muscle: Muscle) {
        Motion.animate(Motion.tap) { selected = selected == muscle ? nil : muscle }
    }

    /// Names the tapped muscle, including ones with no row below because they weren't trained.
    private func inspection(_ statuses: [Muscle: Recovery.Status], now: Date) -> some View {
        let text: String
        if let selected {
            if let status = statuses[selected] {
                text = "\(selected.label) · \(RecoveryStyle.readyText(status, now: now))"
            } else {
                text = "\(selected.label) · Not trained in the last 7 days"
            }
        } else {
            text = "Tap a muscle to see it."
        }
        return Text(text)
            .font(Typo.body(13, selected == nil ? .medium : .semibold))
            .foregroundStyle(selected == nil ? Theme.ink3 : Theme.ink)
            .multilineTextAlignment(.center)
    }

    /// What VoiceOver reads for the figure; the rows below carry the detail.
    private func figureSummary(_ sorted: [Recovery.Status]) -> String {
        let resting = sorted.filter { !$0.isReady }.compactMap { Muscle(rawValue: $0.muscle)?.label }
        return resting.isEmpty
            ? "Body figure. All muscles are ready."
            : "Body figure. Still recovering: \(resting.joined(separator: ", "))."
    }

    @ViewBuilder private var trainedLegend: some View {
        legend(Theme.hot, "Just trained")
        legend(RecoveryStyle.recovering(progress: 1), "Recovering")
    }

    @ViewBuilder private var restedLegend: some View {
        legend(RecoveryStyle.ready, "Ready")
        legend(AnatomyFigure.untrained, "Not trained")
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 9, height: 9).accessibilityHidden(true)
            Text(text).font(Typo.body(12.5, .medium)).foregroundStyle(Theme.ink2)
        }
    }

    private func row(_ muscle: Muscle, _ status: Recovery.Status, now: Date) -> some View {
        Button {
            toggle(muscle)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(alignment: .firstTextBaseline) {
                    Text(muscle.label).font(Typo.body(15, .semibold)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text(RecoveryStyle.readyText(status, now: now))
                        .font(Typo.body(13, .semibold))
                        .foregroundStyle(status.isReady ? Theme.good : Theme.hot)
                }
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        // Not `fill`, which is the selected row's background.
                        Capsule().fill(Theme.line)
                        Capsule().fill(RecoveryStyle.color(status))
                            .frame(width: max(6, proxy.size.width * status.progress))
                    }
                }
                .frame(height: 6)
                Text("Trained \(status.lastTrained.formatted(.relative(presentation: .named)))")
                    .font(Typo.body(12))
                    .foregroundStyle(Theme.ink3)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(selected == muscle ? Theme.fill : .clear)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == muscle ? .isSelected : [])
    }
}

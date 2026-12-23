import SwiftUI
import Overlo4dCore
import Overlo4dKit

/// Navigation value for the training load screen.
struct TrainingLoadRoute: Hashable {}

/// The load check on Home. Opens the training load screen.
struct TrainingLoadCard: View {
    @Environment(GymStore.self) private var gym

    var body: some View {
        let flags = gym.workouts.isEmpty ? [] : gym.loadReport().flags
        let serious = flags.filter { $0.severity == 2 }.count
        let headline = if gym.workouts.isEmpty {
            "Log a workout to check your load"
        } else if serious > 0 {
            "\(serious) \(serious == 1 ? "thing" : "things") to ease off"
        } else if !flags.isEmpty {
            "\(flags.count) \(flags.count == 1 ? "thing" : "things") to look at"
        } else {
            "Training load looks good"
        }

        NavigationLink(value: TrainingLoadRoute()) {
            HStack(spacing: 14) {
                Image(systemName: serious > 0 ? "exclamationmark.triangle.fill" : "gauge.with.needle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(serious > 0 ? Theme.hot : Theme.accent)
                    .frame(width: 42, height: 42)
                    .background(serious > 0 ? Theme.hot.opacity(0.16) : Theme.accentSoft, in: .rect(cornerRadius: 13))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Training load").eyebrow(11)
                    Text(headline).font(Typo.body(15, .semibold)).foregroundStyle(Theme.ink)
                    if let first = flags.first {
                        Text(first.title)
                            .font(Typo.body(13))
                            .foregroundStyle(Theme.ink3)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").accessibilityHidden(true)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.ink3)
            }
            .card(padding: 14)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

/// What the load check flags and the weekly sets per muscle.
struct TrainingLoadView: View {
    @Environment(GymStore.self) private var gym
    @Environment(SleepStore.self) private var sleep

    var body: some View {
        let report = gym.loadReport()

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Training load").display(40)
                    Text("Weekly sets per muscle and where you're doing too much.")
                        .font(Typo.body(15))
                        .foregroundStyle(Theme.ink2)
                }

                if let readiness = sleep.report().readiness {
                    ReadinessRow(readiness: readiness)
                }

                if gym.workouts.isEmpty {
                    Text("Finish a workout and the load check starts here.")
                        .font(Typo.body(14))
                        .foregroundStyle(Theme.ink3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card(padding: 14, cornerRadius: 20)
                } else if report.flags.isEmpty {
                    Label("Nothing stands out. Volume and recovery look fine.", systemImage: "checkmark.circle.fill")
                        .font(Typo.body(14, .semibold))
                        .foregroundStyle(Theme.good)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card(padding: 14, cornerRadius: 20)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(report.flags.enumerated()), id: \.offset) { index, flag in
                            if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                            LoadFlagRow(flag: flag)
                        }
                    }
                    .card(padding: 0, cornerRadius: 18)
                }

                if !report.lastWeek.isEmpty {
                    SectionHead("Sets in 7 days")
                    WeeklySetsCard(report: report)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// One thing the load check flagged.
struct LoadFlagRow: View {
    let flag: LoadFlag

    var body: some View {
        let tint = switch flag.severity {
        case 2: Theme.danger
        case 1: Theme.hot
        default: Theme.ink2
        }
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: flag.symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 3) {
                Text(flag.title).font(Typo.body(15, .semibold)).foregroundStyle(Theme.ink)
                Text(flag.detail).font(Typo.body(13)).foregroundStyle(Theme.ink2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
    }
}

/// Hard sets per muscle in the last 7 days against the 10–20 range most people grow in.
struct WeeklySetsCard: View {
    let report: LoadReport

    var body: some View {
        let rows = report.lastWeek.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
        let scale = max(TrainingLoad.highSets * 1.25, rows.first?.value ?? 0)

        VStack(alignment: .leading, spacing: 10) {
            ForEach(rows, id: \.key) { row in
                let color = row.value > TrainingLoad.highSets ? Theme.danger
                    : row.value >= TrainingLoad.productiveSets ? Theme.good : Theme.ink3
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(Muscle.label(row.key)).font(Typo.body(14, .semibold))
                        Spacer()
                        if let usual = report.usualWeek[row.key] {
                            Text("usual \(Self.format(usual))").font(Typo.body(12)).foregroundStyle(Theme.ink3)
                        }
                        Text(Self.format(row.value)).font(Typo.display(18)).monospacedDigit()
                    }
                    GeometryReader { proxy in
                        let width = proxy.size.width
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.line)
                            // The productive range.
                            Rectangle()
                                .fill(Theme.good.opacity(0.14))
                                .frame(width: width * (TrainingLoad.highSets - TrainingLoad.productiveSets) / scale)
                                .offset(x: width * TrainingLoad.productiveSets / scale)
                            Capsule().fill(color).frame(width: max(6, width * min(row.value, scale) / scale))
                        }
                    }
                    .frame(height: 8)
                    .clipShape(.capsule)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Muscle.label(row.key))
                .accessibilityValue("\(Self.format(row.value)) sets")
            }
            HStack(spacing: 14) {
                legend(Theme.ink3, "Under 10")
                legend(Theme.good, "10–20")
                legend(Theme.danger, "Over 20")
            }
            .padding(.top, 4)
            Text("Secondary muscles count as half a set.")
                .font(Typo.body(12))
                .foregroundStyle(Theme.ink3)
        }
        .card(padding: 14, cornerRadius: 20)
    }

    private func legend(_ color: Color, _ text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text).font(Typo.body(12, .semibold)).foregroundStyle(Theme.ink2)
        }
    }

    private static func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }
}

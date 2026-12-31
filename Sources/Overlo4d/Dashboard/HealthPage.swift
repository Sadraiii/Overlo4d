import SwiftUI
import Overlo4dCore
import Overlo4dKit

/// Progress › Health: training, food, water, sleep, weight and activity side by side, each against
/// the stretch before.
struct HealthPage: View {
    enum Span: Int, CaseIterable, Identifiable {
        case week = 7, month = 30, quarter = 90
        var id: Int { rawValue }
        var label: String { "\(rawValue) days" }
    }

    @Environment(GymStore.self) private var gym
    @Environment(FoodStore.self) private var food
    @Environment(SleepStore.self) private var sleep
    @Environment(HealthManager.self) private var health

    @AppStorage("dashboard.layout") private var layoutRaw = ""
    @AppStorage("dashboard.span") private var spanRaw = Span.month.rawValue
    @State private var activity: [DayKey: DailyMetrics.Activity] = [:]
    @State private var editing = false
    /// Fetched here because the sleep screen keeps fewer nights than the longest comparison needs.
    @State private var healthNights: [SleepNight] = []

    private var span: Span { Span(rawValue: spanRaw) ?? .month }

    /// The chosen stretch and the one before it, oldest first.
    private var days: [DailyMetrics] {
        DailyMetrics.days(endingOn: food.today, count: span.rawValue * 2, from: .init(
            workouts: gym.workouts, cardio: gym.cardio, diary: food.diary,
            nights: sleep.nights(health: healthNights), weights: food.weights, activity: activity
        ))
    }

    var body: some View {
        let days = days
        let metrics = DashboardLayout.decode(layoutRaw).visible
        VStack(alignment: .leading, spacing: 14) {
            Picker("Period", selection: $spanRaw) {
                ForEach(Span.allCases) { Text($0.label).tag($0.rawValue) }
            }
            .pickerStyle(.segmented)

            ForEach(metrics) { metric in
                MetricCard(
                    metric: metric, summary: MetricSummary(metric: metric, days: days, today: food.today),
                    span: span.rawValue, goal: goal(for: metric), emptyMessage: emptyMessage(for: metric)
                )
            }

            NavigationLink(value: RecoveryRoute()) { LinkRow(title: "Recovery", symbol: "figure.cooldown") }
                .buttonStyle(.pressable)
            NavigationLink(value: BodyRoute()) { LinkRow(title: "Body measurements", symbol: "ruler") }
                .buttonStyle(.pressable)

            Button { editing = true } label: {
                Label("Choose what's shown", systemImage: "slider.horizontal.3")
                    .font(Typo.body(14, .semibold))
                    .foregroundStyle(Theme.ink2)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)

            Text("Averages count only days with something recorded. Sleep score, recovery and calorie goals are estimates, not medical measurements.")
                .font(Typo.body(12.5))
                .foregroundStyle(Theme.ink3)
        }
        .animation(.snappy, value: span)
        .sheet(isPresented: $editing) { DashboardLayoutSheet(layoutRaw: $layoutRaw) }
        .task(id: "\(span.rawValue) \(health.isConnected)") {
            let days = span.rawValue * 2
            activity = await health.activity(days: days)
            let since = Calendar.current.date(byAdding: .day, value: -days, to: .now) ?? .now
            healthNights = SleepAnalysis.nights(from: await health.sleepSegments(since: since))
        }
    }

    private func goal(for metric: DashboardMetric) -> Double? {
        switch metric {
        case .calories: food.hasGoal ? food.goal.kcal : nil
        case .protein: food.hasGoal ? food.goal.protein : nil
        case .water: Double(food.waterGoal)
        case .sleep: sleep.goalHours
        case .weight: food.profile.flatMap { $0.goal == .maintain ? nil : $0.targetKg }
        case .training, .steps, .activeEnergy: nil
        }
    }

    private func emptyMessage(for metric: DashboardMetric) -> String {
        switch metric {
        case .training: "Finish a workout and it shows here."
        case .calories, .protein: "Log food to see this."
        case .water: "Tap the glasses in Food to log water."
        case .sleep: "Log a night in Sleep, or connect Apple Health."
        case .weight: "Log your weight in Food, or connect Apple Health."
        case .steps, .activeEnergy: health.isConnected ? "Apple Health has nothing for these days." : "Connect Apple Health in Settings."
        }
    }
}

private struct MetricCard: View {
    let metric: DashboardMetric
    let summary: MetricSummary
    let span: Int
    let goal: Double?
    let emptyMessage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(metric.title).display(16)
                Spacer()
                Text(caption).font(Typo.body(12.5)).foregroundStyle(Theme.ink3)
            }
            if let average = summary.average ?? summary.points.last?.value {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(format(average))
                        .font(Typo.display(34))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Spacer()
                    if let change = summary.change {
                        Text("\(change >= 0 ? "+" : "−")\(format(abs(change))) vs the \(span) days before")
                            .font(Typo.body(12.5, .semibold))
                            .foregroundStyle(Theme.ink2)
                    }
                }
                TrendChart(
                    points: summary.points.map { .init(date: $0.day.date(), value: shown($0.value)) },
                    style: metric == .weight ? .line : .bars,
                    goal: goal.map(shown),
                    format: formatShown
                )
            } else {
                EmptyStateView(symbol: "chart.bar", title: "Nothing yet", message: emptyMessage)
            }
        }
        .card(padding: 14)
    }

    private var caption: String {
        switch metric {
        case .training: "Sets per training day"
        case .weight: "Average"
        default: "Daily average"
        }
    }

    /// Weight is stored in kg and charted in the chosen unit.
    private func shown(_ value: Double) -> Double {
        metric == .weight ? Units.weight.fromKg(value) : value
    }

    private func format(_ value: Double) -> String { formatShown(shown(value)) }

    private func formatShown(_ value: Double) -> String {
        func number(_ digits: Int) -> String { value.formatted(.number.precision(.fractionLength(0...digits))) }
        return switch metric {
        case .training: "\(number(0)) sets"
        case .calories, .activeEnergy: "\(number(0)) kcal"
        case .protein: "\(number(0)) g"
        case .water: "\(number(1)) glasses"
        case .sleep: Fmt.duration(value * 3600)
        case .weight: "\(number(1)) \(Fmt.unit)"
        case .steps: number(0)
        }
    }
}

private struct LinkRow: View {
    let title: String
    let symbol: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 34, height: 34)
                .foregroundStyle(Theme.accent)
                .background(Theme.accentSoft, in: .rect(cornerRadius: 10))
                .accessibilityHidden(true)
            Text(title).font(Typo.body(15, .semibold))
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.ink3)
                .accessibilityHidden(true)
        }
        .foregroundStyle(Theme.ink)
        .card(padding: 10, cornerRadius: 18)
    }
}

/// Switch metrics on and off and drag them into order.
private struct DashboardLayoutSheet: View {
    @Binding var layoutRaw: String
    @Environment(\.dismiss) private var dismiss
    @State private var layout = DashboardLayout.standard

    var body: some View {
        NavigationStack {
            List {
                ForEach(layout.order) { metric in
                    Toggle(metric.title, isOn: Binding(
                        get: { !layout.hidden.contains(metric) },
                        set: { isOn in
                            if isOn { layout.hidden.remove(metric) } else { layout.hidden.insert(metric) }
                        }
                    ))
                    .font(Typo.body(15, .semibold))
                }
                .onMove { layout.order.move(fromOffsets: $0, toOffset: $1) }
                .cardRow()
            }
            .environment(\.editMode, .constant(.active))
            .screenBackground()
            .navigationTitle("Health page")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
            .onAppear { layout = DashboardLayout.decode(layoutRaw) }
            .onChange(of: layout) { layoutRaw = layout == .standard ? "" : layout.encoded }
        }
        .presentationDetents([.medium, .large])
    }
}

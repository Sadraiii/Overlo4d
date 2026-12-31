import Charts
import SwiftUI
import Overlo4dCore
import Overlo4dKit

/// A day-by-day chart with a goal line. Touch and drag to read a day's value.
struct TrendChart: View {
    enum Style { case line, bars }

    struct Point: Identifiable {
        var id: Date { date }
        let date: Date
        let value: Double
    }

    let points: [Point]
    var style = Style.line
    var goal: Double?
    var height: CGFloat = 130
    /// Writes a value with its unit, for the read-out and VoiceOver.
    let format: (Double) -> String

    @State private var selection: Date?

    /// The recorded point nearest the finger.
    private var selected: Point? {
        selection.flatMap { date in
            points.min { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(selected.map { "\($0.date.formatted(.dateTime.weekday().day().month())) · \(format($0.value))" } ?? " ")
                .font(Typo.body(12.5, .semibold))
                .foregroundStyle(Theme.ink2)
                .accessibilityHidden(true)
            chart
                .chartXSelection(value: $selection)
                .chartYAxis { AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) }
                .frame(height: height)
        }
        .sensoryFeedback(.selection, trigger: selected?.date)
    }

    private var chart: some View {
        Chart {
            ForEach(points) { point in
                switch style {
                case .bars:
                    BarMark(x: .value("Day", point.date, unit: .day), y: .value("Value", point.value))
                        .foregroundStyle(Theme.accent.opacity(selected == nil || selected?.date == point.date ? 1 : 0.4))
                        .cornerRadius(3)
                        .accessibilityLabel(point.date.formatted(.dateTime.day().month(.wide)))
                        .accessibilityValue(format(point.value))
                case .line:
                    LineMark(x: .value("Day", point.date, unit: .day), y: .value("Value", point.value))
                        .foregroundStyle(Theme.accent)
                        .interpolationMethod(.monotone)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    PointMark(x: .value("Day", point.date, unit: .day), y: .value("Value", point.value))
                        .foregroundStyle(Theme.accent)
                        .symbolSize(selected?.date == point.date ? 70 : 16)
                        .accessibilityLabel(point.date.formatted(.dateTime.day().month(.wide)))
                        .accessibilityValue(format(point.value))
                }
            }
            if let goal {
                RuleMark(y: .value("Goal", goal))
                    .foregroundStyle(Theme.ink3)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .accessibilityLabel("Goal")
                    .accessibilityValue(format(goal))
            }
        }
        // Lines start near the data; bars must start at zero to compare fairly.
        .chartYScale(domain: .automatic(includesZero: style == .bars))
    }
}

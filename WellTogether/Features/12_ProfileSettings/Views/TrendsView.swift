import SwiftUI
import Charts

// Weekly Trends — Account, Profile & Analytics (Sprint 4)
// OWNER: Ali Hussain
// One measure at a time, one bar per 7 days. Every number is also listed under the chart.

/// The Weekly Trends screen.
struct TrendsView: View {
    @Environment(AppEnvironment.self) private var env
    @State private var metric: TrendMetric = .workouts
    @State private var weekCount = 8
    @State private var selectedLabel: String?

    var body: some View {
        let trend = WeeklyTrend(metric: metric, weekCount: weekCount, env: env)

        WTScreen(title: "Weekly Trends", subtitle: "Private to you.") {
            FlowLayout(spacing: 8) {
                ForEach(TrendMetric.allCases, id: \.self) { option in
                    SelectableChip(title: option.rawValue, isSelected: metric == option) { metric = option }
                }
            }
            FilterChips(options: WeeklyTrend.weekOptions, selection: $weekCount) { "\($0) weeks" }

            if trend.hasData {
                WTCard {
                    VStack(alignment: .leading, spacing: 12) {
                        header(trend)
                        chart(trend)
                    }
                }
                numbers(trend)
            } else {
                EmptyStateView(systemImage: "chart.bar.xaxis", title: "Nothing logged yet",
                               message: "\(metric.explanation) will show up here.")
            }
        }
        .onChange(of: metric) { _, _ in selectedLabel = nil }
        .onChange(of: weekCount) { _, _ in selectedLabel = nil }
        .wtBackPill("Analytics")
    }

    /// The value of the selected week, or of the newest one.
    private func header(_ trend: WeeklyTrend) -> some View {
        let selected = trend.weeks.first { $0.label == selectedLabel }
        return VStack(alignment: .leading, spacing: 2) {
            SectionLabel(selected.map { "7 days from \($0.label)" } ?? "Last 7 days")
            Text(trend.text((selected ?? trend.weeks.last)?.value))
                .font(.system(.title2, weight: .heavy)).fontWidth(.condensed)
                .foregroundStyle(WTColor.textPrimary)
            Text(selected == nil ? trend.changeText : metric.explanation).wtSecondaryText()
        }
    }

    /// The bar chart with the target line. Pressing a bar selects its week.
    private func chart(_ trend: WeeklyTrend) -> some View {
        let labels = trend.weeks.map(\.label)
        // Skip labels when there are many weeks, counting back so the newest week always has one.
        let step = weekCount > 8 ? 3 : weekCount > 4 ? 2 : 1
        let shownLabels = labels.enumerated().filter { (labels.count - 1 - $0.offset) % step == 0 }.map(\.element)

        return Chart {
            ForEach(trend.weeks) { week in
                if let value = week.value {
                    BarMark(x: .value("Week", week.label), y: .value(trend.unit, value), width: .ratio(0.55))
                        .cornerRadius(4)
                        .foregroundStyle(metric.tint)
                        .opacity(selectedLabel == nil || selectedLabel == week.label ? 1 : 0.4)
                }
            }
            if let target = trend.target {
                RuleMark(y: .value("Target", target))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(WTColor.textSecondary)
                    .annotation(position: .top, alignment: .leading) {
                        Text("Target").font(.caption2).foregroundStyle(WTColor.textSecondary)
                    }
            }
        }
        .chartXScale(domain: labels)
        .chartXAxis {
            AxisMarks(values: shownLabels) { _ in
                AxisValueLabel().foregroundStyle(WTColor.textSecondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { _ in
                AxisGridLine().foregroundStyle(WTColor.border)
                AxisValueLabel().foregroundStyle(WTColor.textSecondary)
            }
        }
        .chartXSelection(value: $selectedLabel)
        .frame(height: 220)
        .accessibilityLabel("\(metric.rawValue) for the last \(weekCount) weeks. The numbers are listed below.")
    }

    /// The same numbers as text, for people who cannot read the chart.
    private func numbers(_ trend: WeeklyTrend) -> some View {
        VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Numbers")
            WTCard(padding: 14) {
                VStack(spacing: 10) {
                    ForEach(trend.weeks.reversed()) { week in
                        HStack {
                            Text("From \(week.label)").foregroundStyle(WTColor.textSecondary)
                            Spacer(minLength: 12)
                            Text(trend.text(week.value)).foregroundStyle(WTColor.textPrimary)
                        }
                        .font(.subheadline)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            Text("Each bar covers 7 days and the last one ends today. \(metric.explanation).")
                .font(.footnote).foregroundStyle(WTColor.textMuted)
        }
    }
}

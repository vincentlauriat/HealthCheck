import SwiftUI
import Charts

/// Volume prévu de chaque semaine, et ce qui a été couru sur les semaines
/// déjà commencées : toute la préparation d'un coup d'œil. Chaque barre
/// porte la couleur du rôle de sa semaine, la légende sert de clé.
struct PlanOverviewChart: View {
    let plan: TrainingPlan
    let weekReviews: [WeekReview]

    private static let executedLabel = "Couru"

    /// La couleur d'un rôle de semaine : la teinte du plan pour la montée,
    /// atténuée pour les semaines allégées ; deux teintes voisines pour le
    /// pic et l'affûtage ; vigilance pour les semaines de course, qui
    /// demandent de la retenue ; presque rien pour la semaine de clôture.
    static func color(for role: WeekRole) -> Color {
        switch role {
        case .build: return HCColor.brand
        case .recovery: return HCColor.brand.opacity(0.45)
        case .peak: return HCColor.Metric.indigo
        case .taper: return HCColor.Metric.green
        case .raceWeek, .tuneUp: return HCColor.caution
        case .currentWeekClosing: return .secondary.opacity(0.3)
        }
    }

    var body: some View {
        let weeks = plan.weeks.filter { !$0.sessions.isEmpty }
        if weeks.count >= 2 {
            let executed = Dictionary(weekReviews.map { ($0.week.monday, $0.progress.executedKm) },
                                      uniquingKeysWith: { first, _ in first })
            let currentMonday = TrainingLabels.currentMonday
            let legend = legend(for: weeks)
            ChartCard("Vue d'ensemble", subtitle: "Prévu contre couru, semaine par semaine") {
                Chart {
                    ForEach(weeks, id: \.monday) { week in
                        BarMark(x: .value("Semaine", week.monday, unit: .weekOfYear),
                                y: .value("Km", week.targetKm))
                            .foregroundStyle(by: .value("Série", TrainingLabels.role(week.role)))
                            .opacity(week.monday < currentMonday ? 0.45 : 1)
                    }
                    ForEach(weeks.filter { executed[$0.monday] != nil }, id: \.monday) { week in
                        PointMark(x: .value("Semaine", week.monday, unit: .weekOfYear),
                                  y: .value("Km", executed[week.monday] ?? 0))
                            .foregroundStyle(by: .value("Série", Self.executedLabel))
                            .symbolSize(60)
                    }
                    RuleMark(x: .value("Semaine", currentMonday, unit: .weekOfYear))
                        .foregroundStyle(.secondary.opacity(0.5))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .annotation(position: .top, alignment: .leading) {
                            Text("Aujourd'hui").font(.caption2).foregroundStyle(HCColor.secondaryText)
                        }
                    ForEach(weeks.filter { $0.tuneUp != nil || $0.role == .raceWeek }, id: \.monday) { week in
                        PointMark(x: .value("Semaine", week.monday, unit: .weekOfYear),
                                  y: .value("Km", week.targetKm))
                            .symbol { Image(systemName: "flag.fill").font(.caption2).foregroundStyle(HCColor.brand) }
                            .annotation(position: .top) {
                                Text(week.tuneUp?.name ?? plan.goal.name)
                                    .font(.caption2).foregroundStyle(HCColor.brand).lineLimit(1)
                            }
                    }
                }
                .chartForegroundStyleScale(domain: legend.map(\.label), range: legend.map(\.color))
                .chartYAxisLabel("km / semaine")
                // Un seul élément pour VoiceOver : le plan résumé, et le
                // graphique audio des kilomètres prévus, plutôt que chaque
                // barre, chaque point et chaque drapeau.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Vue d'ensemble du plan")
                .accessibilityValue(Self.accessibilitySummary(weeks: weeks, executedKm: executed,
                                                              currentMonday: currentMonday,
                                                              dateFormat: HCFormat.shortDate))
                .accessibilityChartDescriptor(SeriesChartDescriptor(
                    title: "Kilomètres prévus par semaine",
                    points: weeks.map { HoverPoint(date: $0.monday, value: $0.targetKm) },
                    format: Self.km, dateFormat: { "Sem. du " + HCFormat.shortDate($0) }))
            }
        }
    }

    private static func km(_ value: Double) -> String { "\(Int(value.rounded())) km" }

    /// Ce que VoiceOver dit du graphique : la durée du plan, la série des
    /// kilomètres prévus (`ChartSummary`), puis ce qui a été couru sur les
    /// semaines commencées. Pur : la semaine en cours et le format de date
    /// sont des paramètres.
    static func accessibilitySummary(weeks: [PlannedWeek], executedKm: [Date: Double],
                                     currentMonday: Date, dateFormat: (Date) -> String) -> String {
        let count = weeks.count == 1 ? "1 semaine" : "\(weeks.count) semaines"
        let planned = ChartSummary.text(points: weeks.map { HoverPoint(date: $0.monday, value: $0.targetKm) },
                                        format: km, dateFormat: dateFormat)
        let started = weeks.filter { $0.monday <= currentMonday }
        let run: String
        if started.isEmpty {
            run = "Aucune semaine commencée."
        } else {
            let executed = started.reduce(0) { $0 + (executedKm[$1.monday] ?? 0) }
            let target = started.reduce(0) { $0 + $1.targetKm }
            let weeksText = started.count == 1 ? "la semaine commencée" : "les \(started.count) semaines commencées"
            run = "Couru \(km(executed)) sur \(km(target)) prévus sur \(weeksText)."
        }
        return "Plan de \(count). \(planned) \(run)"
    }

    /// La légende ne montre que les rôles présents dans ce plan, dans
    /// l'ordre du plan, puis « Couru ».
    private func legend(for weeks: [PlannedWeek]) -> [(label: String, color: Color)] {
        var seen: Set<String> = []
        var entries: [(label: String, color: Color)] = []
        for week in weeks {
            let label = TrainingLabels.role(week.role)
            if seen.insert(label).inserted {
                entries.append((label, Self.color(for: week.role)))
            }
        }
        entries.append((Self.executedLabel, .primary))
        return entries
    }
}

#if DEBUG
#Preview("Vue d'ensemble") {
    let plan = TrainingPreviewData.plan
    let reviews = plan.weeks.prefix(4).enumerated().map { index, week in
        WeekReview(week: week, progress: WeekProgress(matched: [], offPlan: [],
                                                      executedKm: week.targetKm * [0.9, 1.05, 0.6, 0.4][index]))
    }
    PlanOverviewChart(plan: plan, weekReviews: reviews)
        .padding()
        .frame(width: 960)
}
#endif

import SwiftUI
import Charts

/// Le volet de droite quand aucune séance n'est sélectionnée : la semaine
/// en cours en une phrase et trois tuiles, puis douze semaines de volume.
struct WorkoutsOverview: View {
    @ObservedObject var viewModel: WorkoutsViewModel

    private let columns = [GridItem(.adaptive(minimum: 175, maximum: 260), spacing: HCSpacing.md)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                ScreenHeader(eyebrow: "Séances", title: headline, tint: WorkoutsView.tint)

                if viewModel.recentWorkouts.isEmpty {
                    // Des tuiles à zéro sous l'état vide ne diraient rien de
                    // plus : l'état vide suffit.
                    EmptyState(title: "Aucune séance récente",
                               message: "Les séances enregistrées par l'Apple Watch apparaîtront ici après un import.",
                               systemImage: "figure.run")
                } else {
                    VStack(alignment: .leading, spacing: HCSpacing.md) {
                        SectionHeader("Cette semaine")
                        LazyVGrid(columns: columns, alignment: .leading, spacing: HCSpacing.md) {
                            StatTile(style: MetricStyle(title: "Séances", unit: "", systemImage: "figure.run", tint: WorkoutsView.tint),
                                     value: "\(viewModel.thisWeekCount)")
                            StatTile(style: MetricStyle(title: "Durée", unit: "", systemImage: "clock.fill", tint: HCColor.Metric.blue),
                                     value: WorkoutFormat.duration(viewModel.thisWeekMinutes))
                            StatTile(style: MetricStyle(title: "Calories", unit: "kcal", systemImage: "flame.fill", tint: HCColor.Metric.red),
                                     value: viewModel.thisWeekKcal.formatted(.number.precision(.fractionLength(0))))
                        }
                    }
                }

                if viewModel.weeklyVolumes.contains(where: { $0.totalMinutes > 0 }) {
                    ChartCard("Volume hebdomadaire", subtitle: "Minutes par activité sur les 12 dernières semaines.", height: 220) {
                        volumeChart
                    }
                }
            }
            .hcScreen()
        }
    }

    /// « 3 séances cette semaine : 2 h 14 et 1 240 kcal. »
    private var headline: String {
        let count = viewModel.thisWeekCount
        guard count > 0 else { return "Aucune séance cette semaine." }
        let sessions = count == 1 ? "1 séance" : "\(count) séances"
        var parts: [String] = []
        if viewModel.thisWeekMinutes > 0 { parts.append(WorkoutFormat.duration(viewModel.thisWeekMinutes)) }
        if viewModel.thisWeekKcal > 0 {
            parts.append(viewModel.thisWeekKcal.formatted(.number.precision(.fractionLength(0))) + " kcal")
        }
        guard !parts.isEmpty else { return "\(sessions) cette semaine." }
        return "\(sessions) cette semaine : \(parts.joined(separator: " et "))."
    }

    /// Une barre par semaine : la lecture et le résumé VoiceOver se posent
    /// en son milieu et annoncent le lundi.
    private static let halfWeek: TimeInterval = 3.5 * 86_400

    private var volumeChart: some View {
        Chart {
            ForEach(viewModel.weeklyVolumes, id: \.weekStart) { week in
                ForEach(week.minutesByActivity.sorted(by: { $0.key < $1.key }), id: \.key) { activity, minutes in
                    BarMark(
                        x: .value("Semaine", week.weekStart, unit: .weekOfYear),
                        y: .value("Minutes", minutes)
                    )
                    .foregroundStyle(by: .value("Activité", activity))
                }
            }
        }
        .chartHoverReadout(points: viewModel.weeklyVolumes.map {
                               HoverPoint(date: $0.weekStart.addingTimeInterval(Self.halfWeek), value: $0.totalMinutes)
                           },
                           tint: HCColor.brand,
                           accessibilityTitle: "Volume hebdomadaire",
                           dateFormat: { "Sem. du " + HCFormat.shortDate($0.addingTimeInterval(-Self.halfWeek)) },
                           format: { "\(Int($0.rounded())) min" })
    }
}

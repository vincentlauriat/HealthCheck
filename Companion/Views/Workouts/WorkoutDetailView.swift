import SwiftUI

/// Une séance sur iPhone, comme le volet de détail du Mac : la phrase qui
/// la résume, sa trace GPS si elle existe, puis ses chiffres en tuiles —
/// seulement ceux que l'export fournit.
///
/// Poussée sur un écran étroit, à droite de la liste sur un écran large.
/// Elle porte son propre défilement.
struct WorkoutDetailView: View {
    let workout: WorkoutItem

    var body: some View {
        ScrollView {
            WorkoutDetailContent(workout: workout)
                .hcScreen()
        }
        // Le volet de détail est étroit même sur un écran large (la liste
        // en prend 260 points) : une seule colonne, marges d'écran étroit.
        .environment(\.isWideLayout, false)
    }
}

/// Le contenu du détail, sans la `ScrollView`.
struct WorkoutDetailContent: View {
    let workout: WorkoutItem

    private let columns = [GridItem(.adaptive(minimum: 130), spacing: HCSpacing.md)]

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            ScreenHeader(eyebrow: eyebrow, title: headline, tint: HCColor.brand)

            if let routeURL = workout.routeURL {
                CompanionRouteMapView(routeURL: routeURL, height: 320)
            } else {
                Label("Pas de trace GPS pour cette séance.", systemImage: "map")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .hcInset()
            }

            VStack(alignment: .leading, spacing: HCSpacing.md) {
                SectionHeader("Détail")
                LazyVGrid(columns: columns, alignment: .leading, spacing: HCSpacing.md) {
                    if let minutes = workout.minutes {
                        StatTile(style: MetricStyle(title: "Durée", unit: "", systemImage: "clock.fill", tint: .blue),
                                 value: WorkoutText.duration(minutes))
                    }
                    if let distance = workout.distanceKm, distance > 0 {
                        StatTile(style: .distance,
                                 value: distance.formatted(.number.precision(.fractionLength(1))))
                    }
                    if let pace = WorkoutText.pace(workout) {
                        StatTile(style: MetricStyle(title: "Allure", unit: "/km", systemImage: "speedometer", tint: .teal),
                                 value: PaceEngine.paceText(minutesPerKm: pace))
                    }
                    if let energy = workout.energyKcal, energy > 0 {
                        StatTile(style: MetricStyle(title: "Calories", unit: "kcal", systemImage: "flame.fill", tint: .red),
                                 value: energy.formatted(.number.precision(.fractionLength(0))))
                    }
                    if let heartRate = workout.averageHeartRate {
                        StatTile(style: MetricStyle(title: "FC moyenne", unit: "bpm", systemImage: "heart.fill", tint: .pink),
                                 value: heartRate.formatted(.number.precision(.fractionLength(0))))
                    }
                }
            }
        }
    }

    /// « Samedi 29 novembre · 09:12 »
    private var eyebrow: String {
        HCFormat.capitalized(HCFormat.longDate(workout.startDate)) + " · " + WorkoutText.hour(workout.startDate)
    }

    /// « Course · 12,4 km en 1 h 02. » — et moins quand l'export en dit moins.
    private var headline: String {
        let distance = workout.distanceKm.flatMap { $0 > 0 ? WorkoutText.distance($0) : nil }
        let duration = workout.minutes.map(WorkoutText.duration)
        switch (distance, duration) {
        case let (distance?, duration?): return "\(workout.label) · \(distance) en \(duration)."
        case let (distance?, nil): return "\(workout.label) · \(distance)."
        case let (nil, duration?): return "\(workout.label) · \(duration)."
        case (nil, nil): return "\(workout.label)."
        }
    }
}

/// Une ligne de la liste des séances : l'activité, le jour et l'heure, et à
/// droite la distance — ou la durée pour une séance sans distance.
struct CompanionWorkoutRow: View {
    let workout: WorkoutItem
    var isSelected = false

    var body: some View {
        HStack(spacing: HCSpacing.md) {
            IconBadge(systemImage: WorkoutStatsEngine.icon(for: workout.label),
                      tint: MetricStyle.exercise.tint, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(workout.label)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                // Une ligne, même dans la colonne de 260 points : « mercredi
                // 19:37 » devient « mer. 19:37 » plutôt que de se couper.
                HStack(spacing: 4) {
                    ViewThatFits(in: .horizontal) {
                        Text(dateLine(weekday: .wide))
                        Text(dateLine(weekday: .abbreviated))
                    }
                    .lineLimit(1)
                    if workout.routeURL != nil {
                        Image(systemName: "map")
                            .accessibilityLabel("avec trace GPS")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: HCSpacing.sm)
            trailingStat
                .fixedSize()
        }
        .padding(.horizontal, HCSpacing.sm)
        .padding(.vertical, HCSpacing.sm)
        .background(isSelected ? HCColor.brand.opacity(0.15) : Color.clear,
                    in: RoundedRectangle(cornerRadius: HCRadius.inner, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// « lundi 18:30 » : la semaine est donnée par la section.
    private func dateLine(weekday: Date.FormatStyle.Symbol.Weekday) -> String {
        workout.startDate.formatted(.dateTime.weekday(weekday).hour().minute().locale(HCFormat.locale))
    }

    @ViewBuilder
    private var trailingStat: some View {
        if let distance = workout.distanceKm, distance > 0 {
            StatText(WorkoutText.distance(distance), systemImage: "location")
        } else if let minutes = workout.minutes {
            StatText(WorkoutText.duration(minutes), systemImage: "clock")
        }
    }
}

/// Une semaine de la liste des séances.
struct CompanionWorkoutWeek: Identifiable, Equatable {
    let weekStart: Date
    let title: String
    let workouts: [WorkoutItem]

    var id: Date { weekStart }

    /// Les séances, déjà triées de la plus récente à la plus ancienne,
    /// groupées par semaine sans retrier — comme la liste du Mac
    /// (`WorkoutsView.sections`), avec `now` et `calendar` en paramètres.
    static func grouping(_ workouts: [WorkoutItem], now: Date, calendar: Calendar) -> [CompanionWorkoutWeek] {
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start
        let lastWeek = thisWeek.flatMap { calendar.date(byAdding: .weekOfYear, value: -1, to: $0) }

        var ordered: [Date] = []
        var byWeek: [Date: [WorkoutItem]] = [:]
        for workout in workouts {
            let weekStart = calendar.dateInterval(of: .weekOfYear, for: workout.startDate)?.start ?? workout.startDate
            if byWeek[weekStart] == nil { ordered.append(weekStart) }
            byWeek[weekStart, default: []].append(workout)
        }

        return ordered.map { weekStart in
            let title: String
            if weekStart == thisWeek {
                title = "Cette semaine"
            } else if weekStart == lastWeek {
                title = "Semaine dernière"
            } else {
                title = "Semaine du \(HCFormat.shortDate(weekStart))"
            }
            return CompanionWorkoutWeek(weekStart: weekStart, title: title, workouts: byWeek[weekStart] ?? [])
        }
    }
}

/// Formats des séances, comme `WorkoutFormat` sur le Mac.
enum WorkoutText {
    /// « 12,4 km »
    static func distance(_ km: Double) -> String {
        km.formatted(.number.precision(.fractionLength(1))) + " km"
    }

    /// « 1 h 02 », « 45 min »
    static func duration(_ minutes: Double) -> String {
        PaceEngine.durationText(minutes: minutes)
    }

    /// « 18:30 »
    static func hour(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(HCFormat.locale))
    }

    /// Minutes par kilomètre. En dessous de 500 m l'allure dit surtout
    /// l'imprécision du GPS : on ne l'affiche pas.
    static func pace(_ workout: WorkoutItem) -> Double? {
        guard let distance = workout.distanceKm, distance >= 0.5,
              let minutes = workout.minutes, minutes > 0 else { return nil }
        return minutes / distance
    }
}

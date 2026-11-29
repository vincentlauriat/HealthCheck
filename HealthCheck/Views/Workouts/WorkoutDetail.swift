import SwiftUI

/// Le volet de droite pour une séance : la phrase qui la résume, sa trace
/// GPS si elle existe, puis ses chiffres en tuiles — seulement ceux que
/// l'export fournit, jamais un tiret à la place d'une valeur absente.
struct WorkoutDetail: View {
    let workout: WorkoutItem

    private let columns = [GridItem(.adaptive(minimum: 175, maximum: 260), spacing: HCSpacing.md)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                ScreenHeader(eyebrow: eyebrow, title: headline, tint: WorkoutsView.tint)

                if let routeURL = workout.routeURL {
                    RouteMapView(routeURL: routeURL)
                        .frame(height: 340)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: HCRadius.card, style: .continuous))
                        .hcCard(padding: 0)
                }

                VStack(alignment: .leading, spacing: HCSpacing.md) {
                    SectionHeader("Détail")
                    LazyVGrid(columns: columns, alignment: .leading, spacing: HCSpacing.md) {
                        if let minutes = workout.minutes {
                            StatTile(style: MetricStyle(title: "Durée", unit: "", systemImage: "clock.fill", tint: .blue),
                                     value: WorkoutFormat.duration(minutes))
                        }
                        if let distance = workout.distanceKm, distance > 0 {
                            StatTile(style: .distance,
                                     value: distance.formatted(.number.precision(.fractionLength(1))))
                        }
                        if let pace {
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
            .hcScreen()
        }
    }

    /// « Samedi 29 novembre · 09:12 »
    private var eyebrow: String {
        HCFormat.capitalized(HCFormat.longDate(workout.startDate)) + " · " + WorkoutFormat.hour(workout.startDate)
    }

    /// « Course · 12,4 km en 1 h 02. » — et moins quand l'export en dit moins.
    private var headline: String {
        let distance = workout.distanceKm.flatMap { $0 > 0 ? WorkoutFormat.distance($0) : nil }
        let duration = workout.minutes.map(WorkoutFormat.duration)
        switch (distance, duration) {
        case let (distance?, duration?): return "\(workout.label) · \(distance) en \(duration)."
        case let (distance?, nil): return "\(workout.label) · \(distance)."
        case let (nil, duration?): return "\(workout.label) · \(duration)."
        case (nil, nil): return "\(workout.label)."
        }
    }

    /// Minutes par kilomètre. En dessous de 500 m l'allure dit surtout
    /// l'imprécision du GPS : on ne l'affiche pas.
    private var pace: Double? {
        guard let distance = workout.distanceKm, distance >= 0.5,
              let minutes = workout.minutes, minutes > 0 else { return nil }
        return minutes / distance
    }
}

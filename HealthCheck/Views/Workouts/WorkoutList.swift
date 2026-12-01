import SwiftUI

/// Liste maître des séances, groupée par semaine. La sélection est le début
/// de la séance.
struct WorkoutList: View {
    let sections: [WorkoutWeekSection]
    @Binding var selection: Date?

    var body: some View {
        List(selection: $selection) {
            ForEach(sections) { section in
                Section {
                    ForEach(section.workouts, id: \.startDate) { workout in
                        WorkoutRow(workout: workout)
                    }
                } header: {
                    Text(section.title).hcEyebrow()
                }
            }
        }
        .listStyle(.inset)
    }
}

/// Une ligne de la liste : l'activité, le jour et l'heure, et à droite la
/// distance — ou la durée pour une séance sans distance.
struct WorkoutRow: View {
    let workout: WorkoutItem

    var body: some View {
        HStack(spacing: HCSpacing.md) {
            IconBadge(systemImage: WorkoutStatsEngine.icon(for: workout.label),
                      tint: WorkoutsView.tint, size: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(workout.label)
                    .font(.callout.weight(.semibold))
                    .lineLimit(1)
                Text(dateLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: HCSpacing.sm)
            trailingStat
        }
        .padding(.vertical, 3)
        .help(workout.routeURL != nil ? "Cette séance a une trace GPS" : "")
    }

    /// « lundi 18:30 » : la semaine est donnée par la section.
    private var dateLine: String {
        workout.startDate.formatted(.dateTime.weekday(.wide).hour().minute().locale(HCFormat.locale))
    }

    @ViewBuilder
    private var trailingStat: some View {
        // `.secondary` et non `HCColor.secondaryText` : dans une `List` à
        // sélection, le style hiérarchique suit la surbrillance de la ligne.
        if let distance = workout.distanceKm, distance > 0 {
            StatText(WorkoutFormat.distance(distance), systemImage: "location", color: .secondary)
        } else if let minutes = workout.minutes {
            StatText(WorkoutFormat.duration(minutes), systemImage: "clock", color: .secondary)
        }
    }
}

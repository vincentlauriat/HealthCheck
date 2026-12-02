import SwiftUI

/// La saison : chaque course à venir avec sa place, et ce que le plan
/// en fait. C'est ici qu'on ajoute une course, même quand un objectif
/// existe déjà — la v1 n'offrait le formulaire qu'à l'écran vide.
struct SeasonSection: View {
    let races: [RaceGoal]
    let activeGoal: RaceGoal
    let onAdd: () -> Void
    let onEdit: (RaceGoal) -> Void
    let onRemove: (RaceGoal) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Saison") {
                Button(action: onAdd) {
                    Label("Ajouter une course", systemImage: "plus")
                }
                .buttonStyle(.bordered)
            }
            VStack(spacing: HCSpacing.sm) {
                ForEach(races, id: \.id) { race in
                    SeasonRow(race: race, activeGoal: activeGoal,
                              onEdit: { onEdit(race) }, onRemove: { onRemove(race) })
                }
            }
            .hcCard()
        }
    }
}

struct SeasonRow: View {
    let race: RaceGoal
    let activeGoal: RaceGoal
    let onEdit: () -> Void
    let onRemove: () -> Void

    var body: some View {
        let isActive = race.id == activeGoal.id
        let inPlan = race.priority == .tuneUp && race.raceDate < activeGoal.raceDate
        HStack(spacing: HCSpacing.md) {
            IconBadge(systemImage: isActive ? "flag.checkered" : (race.priority == .main ? "flag" : "figure.run"),
                      tint: isActive ? HCColor.brand : .secondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(race.name).font(.callout.weight(.semibold))
                Text(caption(isActive: isActive, inPlan: inPlan))
                    .font(.caption).foregroundStyle(HCColor.secondaryText)
            }
            Spacer()
            StatText(race.distanceKm.formatted(.number.precision(.fractionLength(0...1))) + " km",
                     systemImage: "location.fill")
            if race.elevationGainM > 0 {
                StatText("D+ \(Int(race.elevationGainM.rounded())) m", systemImage: "mountain.2.fill")
            }
            Button(action: onEdit) {
                Image(systemName: "pencil")
            }
            .buttonStyle(.borderless)
            .help("Modifier cette course")
            Button(role: .destructive, action: onRemove) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("Retirer cette course")
        }
        .hcInset()
    }

    private func caption(isActive: Bool, inPlan: Bool) -> String {
        var when = race.raceDate.formatted(.dateTime.day().month(.wide).year().locale(HCFormat.locale))
        if let minutes = race.targetTimeMinutes {
            when += " · objectif " + PaceEngine.durationText(minutes: minutes)
        }
        if isActive { return "Course principale · \(when) · le plan la prépare" }
        if inPlan { return "Préparation · \(when) · intégrée au plan" }
        if race.priority == .main { return "Course principale · \(when) · prochain objectif" }
        return "Préparation · \(when) · après la course principale"
    }
}

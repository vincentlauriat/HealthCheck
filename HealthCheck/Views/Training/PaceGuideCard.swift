import SwiftUI

/// Les allures du plan : temps visé, temps prévu par les efforts récents,
/// allure de course, et le verdict qui les compare.
struct PaceGuideCard: View {
    let guide: PaceGuide

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Allures") {
                Tag(text: verdictLabel, color: verdictColor)
            }
            HStack(alignment: .firstTextBaseline, spacing: HCSpacing.xl) {
                valueColumn("Temps visé", PaceEngine.durationText(minutes: guide.targetRaceMinutes))
                valueColumn("Prévu aujourd'hui", PaceEngine.durationText(minutes: guide.predictedRaceMinutes))
                valueColumn("Allure de course", PaceEngine.paceText(minutesPerKm: guide.targetRacePacePerKm) + " /km")
                Spacer()
            }
            Text(verdictText)
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            Text(referenceText)
                .font(.caption)
                .foregroundStyle(HCColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .hcCard()
    }

    private func valueColumn(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).hcEyebrow()
            Text(value).font(HCType.metricSmall).monospacedDigit()
        }
    }

    // MARK: - Verdict

    private var verdictLabel: String {
        switch guide.verdict {
        case .ambitious: return "Ambitieux"
        case .realistic: return "Réaliste"
        case .comfortable: return "Avec de la marge"
        }
    }

    /// Ambitieux appelle la vigilance, réaliste est bon ; « avec de la
    /// marge » n'est pas un jugement, il garde la teinte du plan.
    private var verdictColor: Color {
        switch guide.verdict {
        case .ambitious: return HCColor.caution
        case .realistic: return HCColor.good
        case .comfortable: return HCColor.brand
        }
    }

    private var verdictText: String {
        let gap = abs(guide.targetRaceMinutes - guide.predictedRaceMinutes)
        let gapText = PaceEngine.durationText(minutes: gap)
        switch guide.verdict {
        case .ambitious:
            return "Votre temps visé est \(gapText) plus rapide que ce que vos efforts récents laissent prévoir. "
                + "C'est possible avec la préparation, mais les allures ci-dessous restent celles de votre niveau "
                + "actuel : les forcer pour coller à l'objectif, c'est le meilleur moyen de se blesser."
        case .realistic:
            return "Votre temps visé correspond à votre niveau actuel. Suivez les allures des séances, "
                + "la progression du plan fera le reste."
        case .comfortable:
            return "Vos efforts récents laissent prévoir \(gapText) de mieux que votre objectif. "
                + "De la marge : partez prudemment, et gardez de la réserve pour la fin."
        }
    }

    private var referenceText: String {
        let ref = guide.reference
        var text = "Référence : votre meilleure sortie des 90 derniers jours, "
            + ref.sourceDistanceKm.formatted(.number.precision(.fractionLength(1))) + " km"
        if let climb = ref.sourceClimbM, climb > 0 {
            text += " et \(Int(climb.rounded())) m de D+"
        }
        text += " le " + ref.sourceDate.formatted(.dateTime.day().month(.wide).locale(HCFormat.locale))
            + ", soit un 10 km plat en " + PaceEngine.durationText(minutes: ref.tenKmEffortMinutes)
            + " (formule de Riegel, \(ref.qualifyingRunCount) sorties examinées)."
        if guide.isTrail {
            text += " Course à dénivelé : la prédiction compte 1 km par 100 m de D+, et les allures "
                + "des séances valent pour le plat. En montée, fiez-vous à la fréquence cardiaque."
        }
        return text
    }
}

/// Quand un temps est visé mais qu'aucune sortie récente ne permet de
/// calculer des allures : le plan reste en zones cardiaques.
struct PaceUnavailableNote: View {
    var body: some View {
        Label("Pas encore d'allures : aucune sortie mesurée d'au moins 3 km dans les 90 derniers jours. "
              + "Le plan reste en zones cardiaques en attendant.",
              systemImage: "stopwatch")
            .font(.callout)
            .foregroundStyle(HCColor.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }
}

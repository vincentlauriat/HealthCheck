import SwiftUI

/// Carte « Forme du jour » de l'iPhone : l'anneau et son verdict en tête, les
/// composantes et ce qui manque en dessous. Pas la `ReadinessCard` du Mac :
/// elle pose l'anneau à côté des composantes (170 points de colonne) et
/// cache la formule dans un popover, deux choix qui ne tiennent pas dans les
/// 280 points que lui laisse l'Accueil large d'un iPhone.
struct HomeReadinessCard: View {
    let readiness: ReadinessScore

    @Environment(\.dynamicTypeSize) private var typeSize

    private var tint: Color {
        readiness.isConclusive ? HCState(score: readiness.value).color : HCColor.brand
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.lg) {
            // Côte à côte quand la carte le permet, l'un sous l'autre sinon :
            // la phrase de préparation ne doit jamais être tronquée.
            // Aux tailles d'accessibilité, toujours l'un sous l'autre : la
            // largeur idéale de 150 points ne dit plus rien d'une phrase en
            // très grand, qui finirait coupée mot à mot à côté de l'anneau.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: HCSpacing.md) {
                    ring
                    verdict
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: HCSpacing.lg) {
                        ring
                        // Largeur idéale déclarée : sans elle, `ViewThatFits`
                        // mesurerait la phrase sur une seule ligne et ne
                        // choisirait jamais la rangée.
                        verdict.frame(idealWidth: 150, maxWidth: .infinity, alignment: .leading)
                    }
                    VStack(alignment: .leading, spacing: HCSpacing.md) {
                        ring
                        verdict
                    }
                }
            }

            VStack(alignment: .leading, spacing: HCSpacing.lg) {
                ForEach(readiness.components, id: \.name) { component in
                    ContributorRow(name: component.name, systemImage: component.systemImage,
                                   score: component.score, detail: component.detail,
                                   share: component.share, depth: component.depthLabel)
                        // Une seule phrase pour VoiceOver : « 62 / 100 » et
                        // « 35 % » se liraient sinon sans leur sens.
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(component.name), \(Int(component.score.rounded())) sur 100, \(component.detail)")
                }
                // Une composante absente ne pénalise pas le score : son poids
                // passe sur les autres. C'est défendable et invisible — d'où
                // ces lignes.
                ForEach(readiness.missing, id: \.name) { missing in
                    MissingContributorRow(name: missing.name, systemImage: missing.systemImage,
                                          action: missing.action, reason: missing.reason,
                                          nominalWeight: missing.nominalWeight)
                        .accessibilityElement(children: .combine)
                }
            }

            // Sur le Mac, ces explications sont des bulles d'aide au survol ;
            // l'iPhone n'a pas de survol : la part reste écrite, la formule
            // (une quinzaine de lignes) se déplie à la demande pour ne pas
            // repousser « Aujourd'hui » deux écrans plus bas.
            VStack(alignment: .leading, spacing: HCSpacing.sm) {
                if readiness.components.contains(where: { $0.share != nil }) {
                    Text("Le pourcentage est la part de chaque composante dans le score, après redistribution du poids des composantes non mesurées.")
                        .font(.caption)
                        .foregroundStyle(HCColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                DisclosureGroup {
                    // Le texte porte du gras en Markdown (« **et** ») : un
                    // `Text` construit sur une `String` l'afficherait tel quel.
                    Text((try? AttributedString(markdown: HealthScoreEngine.formulaExplanation))
                         ?? AttributedString(HealthScoreEngine.formulaExplanation))
                        .font(.caption)
                        .foregroundStyle(HCColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, HCSpacing.xs)
                } label: {
                    Text("Comment ce score est calculé")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(HCColor.secondaryText)
                }
                .tint(HCColor.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcHeroCard(tint: tint, padding: HCSpacing.lg)
    }

    @ViewBuilder
    private var ring: some View {
        if readiness.isConclusive {
            ScoreRing(score: readiness.value, label: "Forme du jour", size: .medium)
        } else {
            ProgressRing(fraction: readiness.measuredWeight, label: "Forme du jour", size: .medium)
        }
    }

    @ViewBuilder
    private var verdict: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xs) {
            if readiness.isConclusive {
                Text(readiness.label)
                    .font(.headline)
                    .foregroundStyle(tint)
            } else {
                // Même règle que sur le Mac : pas de chiffre quand la majorité
                // du panier n'a pas été mesurée — un anneau qui se remplit
                // plutôt qu'un « indisponible » qui sonne comme une panne.
                Text("Score en préparation")
                    .font(.headline)
                Text("\(readiness.measuredWeight.formatted(.percent.precision(.fractionLength(0)))) de données réunies — le score s'affiche à partir de \(HealthScoreEngine.minimumMeasuredWeight.formatted(.percent.precision(.fractionLength(0)))).")
                    .font(.subheadline)
                    .foregroundStyle(HCColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

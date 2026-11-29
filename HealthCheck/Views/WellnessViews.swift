import SwiftUI

/// Carte « Forme du jour » : l'anneau et son verdict à gauche, les
/// composantes et ce qui manque à droite. C'est la carte héros de l'accueil,
/// teintée par l'état du score.
struct ReadinessCard: View {
    let readiness: ReadinessScore
    @State private var showingFormula = false

    private var tint: Color {
        readiness.isConclusive ? HCState(score: readiness.value).color : HCColor.brand
    }

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.xl) {
            VStack(spacing: HCSpacing.md) {
                if readiness.isConclusive {
                    ScoreRing(score: readiness.value, size: .large)
                    Text(readiness.label)
                        .font(.headline)
                        .foregroundStyle(tint)
                } else {
                    // Montrer le chiffre serait pire que ne rien montrer : il
                    // se lirait comme un verdict alors que la majorité du
                    // panier n'a pas été mesurée. L'anneau montre le chemin
                    // parcouru, la colonne de droite ce qui débloque le reste.
                    ProgressRing(fraction: readiness.measuredWeight)
                    Text("Score en préparation")
                        .font(.headline)
                    Text("Il s'affiche à partir de \(HealthScoreEngine.minimumMeasuredWeight.formatted(.percent.precision(.fractionLength(0)))) de données réunies.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(width: 170)

            VStack(alignment: .leading, spacing: HCSpacing.lg) {
                ForEach(readiness.components, id: \.name) { component in
                    ContributorRow(name: component.name, systemImage: component.systemImage,
                                   score: component.score, detail: component.detail,
                                   share: component.share, depth: component.depthLabel)
                }
                // Le score ne pénalise pas une composante absente, il
                // redistribue son poids. Sans cette liste, un score amputé du
                // sommeil affiche « Excellente forme » sans rien laisser voir.
                ForEach(readiness.missing, id: \.name) { missing in
                    MissingContributorRow(name: missing.name, systemImage: missing.systemImage,
                                          action: missing.action, reason: missing.reason,
                                          nominalWeight: missing.nominalWeight)
                }
                HStack {
                    Spacer()
                    Button {
                        showingFormula.toggle()
                    } label: {
                        Label("Comment le score est calculé", systemImage: "info.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .popover(isPresented: $showingFormula, arrowEdge: .bottom) {
                        Text(HealthScoreEngine.formulaExplanation)
                            .font(.callout)
                            .padding()
                            .frame(width: 380)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .hcHeroCard(tint: tint)
    }
}

/// Les observations du moteur, dans une seule carte : une ligne par
/// observation, l'icône teintée par le sentiment.
struct InsightList: View {
    let insights: [Insight]

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(insights.enumerated()), id: \.element.title) { index, insight in
                InsightRow(insight: insight)
                if index < insights.count - 1 {
                    Divider().padding(.vertical, HCSpacing.md)
                }
            }
        }
        .hcCard()
    }
}

struct InsightRow: View {
    let insight: Insight

    private var tint: Color {
        switch insight.sentiment {
        case .positive: return HCColor.good
        case .warning: return HCColor.caution
        case .neutral: return .blue
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.md) {
            IconBadge(systemImage: insight.systemImage, tint: tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(insight.title).font(.callout.weight(.semibold))
                Text(insight.message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }
}

#Preview("Forme du jour") {
    ReadinessCard(readiness: ReadinessScore(
        value: 78, label: "Bonne forme",
        components: [
            ScoreComponent(name: "Sommeil", systemImage: "moon.zzz.fill", score: 84,
                           detail: "7 h 42 cette nuit · habituel 7 h 10", share: 0.35, sampleCount: nil),
            ScoreComponent(name: "FC repos", systemImage: "heart.fill", score: 71,
                           detail: "53 bpm · habituel 51", share: 0.30, sampleCount: 14),
            ScoreComponent(name: "HRV", systemImage: "waveform.path.ecg", score: 66,
                           detail: "48 ms · habituel 52", share: 0.25, sampleCount: 6),
            ScoreComponent(name: "Équilibre d'activité", systemImage: "figure.walk", score: 90,
                           detail: "Hier 480 kcal · habituel 450", share: 0.10, sampleCount: nil)
        ],
        missing: [], measuredWeight: 1
    ))
    .padding()
    .frame(width: 760)
}

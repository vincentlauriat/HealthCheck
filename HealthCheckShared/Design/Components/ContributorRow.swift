import SwiftUI

/// Une composante d'un score : nom, part dans le score, note sur 100 en
/// couleur d'état, barre, et le détail chiffré en dessous.
struct ContributorRow: View {
    let name: String
    let systemImage: String
    let score: Double
    let detail: String
    var share: Double? = nil
    var depth: String? = nil

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.md) {
            Image(systemName: systemImage)
                .font(.callout)
                .foregroundStyle(HCColor.secondaryText)
                .frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(name).font(.callout.weight(.medium))
                    if let share {
                        Text(share.formatted(.percent.precision(.fractionLength(0))))
                            .font(.caption2)
                            .foregroundStyle(HCColor.secondaryText)
                            .help("Part de cette composante dans le score, après redistribution du poids des composantes non mesurées.")
                    }
                    Spacer(minLength: 0)
                    Text("\(Int(score.rounded()))")
                        .font(.callout.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(HCState(score: score).color)
                }
                ScoreBar(score: score)
                HStack(spacing: 4) {
                    Text(detail)
                    if let depth {
                        Text("· \(depth)")
                            .foregroundStyle(HCColor.secondaryText)
                            .help("Nombre d'échantillons derrière la valeur du jour. La moyenne se précise à mesure que la journée avance.")
                    }
                }
                .font(.caption)
                .foregroundStyle(HCColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Une composante absente du score : ce qui la débloque, et le poids qu'elle
/// aurait eu. « à débloquer » plutôt que « non mesuré » : l'un décrit un
/// manque, l'autre ce qu'il reste à faire.
struct MissingContributorRow: View {
    let name: String
    let systemImage: String
    let action: String
    let reason: String
    let nominalWeight: Double

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.md) {
            Image(systemName: systemImage)
                .font(.callout)
                .foregroundStyle(HCColor.secondaryText)
                .frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(name).font(.callout.weight(.medium)).foregroundStyle(HCColor.secondaryText)
                    Spacer()
                    Text("à débloquer")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HCColor.secondaryText)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(HCColor.insetFill, in: Capsule())
                }
                if !action.isEmpty {
                    Text(action)
                        .font(.caption)
                        .foregroundStyle(HCColor.brand)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("\(reason) · poids \(nominalWeight.formatted(.percent.precision(.fractionLength(0)))) réparti sur les autres composantes.")
                    .font(.caption2)
                    .foregroundStyle(HCColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

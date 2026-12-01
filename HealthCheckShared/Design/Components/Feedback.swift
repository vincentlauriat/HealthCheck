import SwiftUI

/// Alerte en ligne (charge, VO₂max, poids) : icône et message sur un fond
/// teinté par la sévérité, jamais tronqué.
struct InlineAlert: View {
    let severity: LoadAlert.Severity
    let message: String

    private var state: HCState { HCState(severity: severity) }

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.sm) {
            Image(systemName: severity == .warning ? "exclamationmark.triangle.fill" : "info.circle.fill")
                .foregroundStyle(state.color)
                .padding(.top, 1)
            Text(message)
                .font(.callout)
                .foregroundStyle(severity == .warning ? .primary : .secondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(HCSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            (severity == .warning ? state.color.opacity(0.10) : HCColor.insetFill),
            in: RoundedRectangle(cornerRadius: HCRadius.inner, style: .continuous)
        )
    }
}

extension InlineAlert {
    init(_ alert: LoadAlert) {
        self.init(severity: alert.severity, message: alert.message)
    }
}

/// État vide d'une section : ce qu'il manque et ce qui le débloque.
struct EmptyState: View {
    let title: String
    let message: String
    let systemImage: String

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: systemImage)
        } description: {
            Text(message)
        }
        .frame(maxWidth: .infinity, minHeight: 180)
        .hcCard()
    }
}

/// Pastille d'état « ● Appairé », « ● Synchronisé il y a 2 h ».
struct StatusPill: View {
    let text: String
    let state: HCState
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage).font(.caption2)
            }
            Circle().fill(state.color).frame(width: 7, height: 7)
            Text(text).font(.caption.weight(.medium))
        }
        .foregroundStyle(HCColor.secondaryText)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(HCColor.insetFill, in: Capsule())
    }
}

/// Étiquette courte teintée : « Fait », « hors plan », « Réaliste ».
struct Tag: View {
    let text: String
    var color: Color = HCColor.secondaryText
    var systemImage: String? = nil

    var body: some View {
        Group {
            if let systemImage {
                Label(text, systemImage: systemImage)
            } else {
                Text(text)
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(color.opacity(0.12), in: Capsule())
    }
}

/// « 12,4 km » avec sa petite icône, pour les lignes de liste.
struct StatText: View {
    let text: String
    let systemImage: String
    var color: Color = HCColor.secondaryText

    init(_ text: String, systemImage: String, color: Color = HCColor.secondaryText) {
        self.text = text
        self.systemImage = systemImage
        self.color = color
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage).font(.caption2)
            Text(text).font(.caption).monospacedDigit()
        }
        .foregroundStyle(color)
    }
}

#Preview("Retours") {
    VStack(alignment: .leading, spacing: 16) {
        InlineAlert(severity: .warning, message: "Charge aiguë 1,6 fois la charge chronique : réduisez le volume cette semaine.")
        InlineAlert(severity: .info, message: "Historique trop court pour un ratio de charge.")
        HStack {
            StatusPill(text: "iPhone · il y a 2 h", state: .good)
            StatusPill(text: "Withings · il y a 4 jours", state: .caution)
            Tag(text: "Fait", color: HCColor.good, systemImage: "checkmark.circle.fill")
            Tag(text: "hors plan")
        }
        EmptyState(title: "Aucune séance récente", message: "Les séances de l'Apple Watch apparaîtront ici après un import.", systemImage: "figure.run")
    }
    .padding()
    .frame(width: 560)
}

import SwiftUI

/// Minutes par zone cardiaque, zone la plus haute en premier. Les barres
/// partagent une même échelle : la plus longue est la zone dominante.
struct ZoneBars: View {
    let minutes: [Double]
    static let names = ["Zone 1", "Zone 2", "Zone 3", "Zone 4", "Zone 5"]
    static let colors: [Color] = HCColor.zones

    var body: some View {
        let maxMinutes = max(minutes.max() ?? 1, 1)
        VStack(alignment: .leading, spacing: HCSpacing.sm) {
            ForEach(Array(minutes.enumerated().reversed()), id: \.offset) { index, value in
                HStack(spacing: HCSpacing.md) {
                    // Le nom en couleur de texte, la teinte de zone sur la
                    // pastille et la barre : un jaune ou un bleu-vert
                    // lisibles en texte sur blanc n'existent pas.
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Self.colors[min(index, Self.colors.count - 1)])
                            .frame(width: 7, height: 7)
                        Text(Self.names[min(index, Self.names.count - 1)])
                            .font(.caption.weight(.semibold))
                    }
                    .frame(width: 62, alignment: .leading)
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(HCColor.insetFill)
                            Capsule()
                                .fill(Self.colors[min(index, Self.colors.count - 1)])
                                .frame(width: max(geo.size.width * value / maxMinutes, value > 0 ? 6 : 0))
                        }
                    }
                    .frame(height: 8)
                    Text("\(Int(value.rounded())) min")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(HCColor.secondaryText)
                        .frame(width: 54, alignment: .trailing)
                }
            }
        }
    }
}

/// Un segment d'une barre de répartition : phases de sommeil, compartiments
/// du corps.
struct PhaseSegment: Identifiable {
    let label: String
    let value: Double
    let color: Color
    /// Texte affiché dans la légende à la place de la valeur brute.
    var valueText: String? = nil

    var id: String { label }
}

/// Barre horizontale segmentée, proportionnelle aux valeurs, avec légende.
struct PhaseBar: View {
    let segments: [PhaseSegment]
    var height: CGFloat = 14

    private var total: Double { segments.reduce(0) { $0 + $1.value } }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.sm) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(segments) { segment in
                        if segment.value > 0, total > 0 {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(segment.color.gradient)
                                .frame(width: max((geo.size.width - CGFloat(segments.count - 1) * 2) * segment.value / total, 3))
                        }
                    }
                }
            }
            .frame(height: height)
#if os(macOS)
            HStack(spacing: HCSpacing.lg) {
                ForEach(segments) { segment in
                    HStack(spacing: 5) {
                        Circle().fill(segment.color).frame(width: 8, height: 8)
                        Text(segment.label).font(.caption).foregroundStyle(HCColor.secondaryText)
                        Text(segment.valueText ?? segment.value.formatted(.number.precision(.fractionLength(1))))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                    }
                }
                Spacer(minLength: 0)
            }
#else
            // Sur une carte d'iPhone (moins de 330 points), les trois entrées
            // ne tiennent pas sur une ligne et seraient tronquées
            // (« Prof… 0 h… ») : elles passent alors l'une sous l'autre.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: HCSpacing.lg) {
                    legendEntries
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: HCSpacing.xs) {
                    legendEntries
                }
            }
#endif
        }
    }

#if !os(macOS)
    private var legendEntries: some View {
        ForEach(segments) { segment in
            HStack(spacing: 5) {
                Circle().fill(segment.color).frame(width: 8, height: 8)
                Text(segment.label).font(.caption).foregroundStyle(HCColor.secondaryText)
                Text(segment.valueText ?? segment.value.formatted(.number.precision(.fractionLength(1))))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
            }
            .fixedSize()
        }
    }
#endif
}

#Preview("Barres") {
    VStack(alignment: .leading, spacing: 24) {
        ZoneBars(minutes: [42, 25, 12, 6, 0])
        PhaseBar(segments: [
            PhaseSegment(label: "Profond", value: 1.4, color: Color(red: 0.22, green: 0.20, blue: 0.65), valueText: "1 h 24"),
            PhaseSegment(label: "REM", value: 1.8, color: .purple, valueText: "1 h 48"),
            PhaseSegment(label: "Léger", value: 4.1, color: Color(red: 0.45, green: 0.62, blue: 0.95), valueText: "4 h 06")
        ])
    }
    .padding()
    .frame(width: 480)
}

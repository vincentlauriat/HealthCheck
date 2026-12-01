import SwiftUI

/// Anneau de score 0-100, teinté par l'état que le score mérite.
struct ScoreRing: View {
    enum Size {
        case large, medium, small

        var diameter: CGFloat {
            switch self {
            case .large: return 150
            case .medium: return 112
            case .small: return 56
            }
        }

        var lineWidth: CGFloat {
            switch self {
            case .large: return 13
            case .medium: return 10
            case .small: return 6
            }
        }

        var valueFont: Font {
            switch self {
            case .large: return .system(size: 44, weight: .bold, design: .rounded)
            case .medium: return .system(size: 32, weight: .bold, design: .rounded)
            case .small: return .system(size: 16, weight: .bold, design: .rounded)
            }
        }
    }

    let score: Double
    var size: Size = .medium
    /// Petit texte sous la valeur ; `nil` pour l'anneau `.small`.
    var caption: String? = "/ 100"
    /// Teinte imposée, quand un score élevé n'est pas une bonne nouvelle
    /// (l'effort : élevé veut dire intense). `nil` : l'état que le score
    /// mérite (70 / 50).
    var tint: Color? = nil

    @State private var animatedProgress: Double = 0
    @Environment(\.hcStaticRender) private var isStatic

    private var ringTint: Color { tint ?? HCState(score: score).color }
    private var progress: Double { isStatic ? score / 100 : animatedProgress }

    var body: some View {
        ZStack {
            Circle()
                .stroke(HCColor.insetFill, lineWidth: size.lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(colors: [ringTint.opacity(0.55), ringTint], center: .center,
                                    startAngle: .degrees(0), endAngle: .degrees(360 * max(progress, 0.01))),
                    style: StrokeStyle(lineWidth: size.lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(Int(score.rounded()))")
                    .font(size.valueFont)
                    .monospacedDigit()
                if let caption, size != .small {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(HCColor.secondaryText)
                }
            }
        }
        .frame(width: size.diameter, height: size.diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Score \(Int(score.rounded())) sur 100")
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) { animatedProgress = score / 100 }
        }
        .onChange(of: score) { _, newScore in
            withAnimation(.easeOut(duration: 0.5)) { animatedProgress = newScore / 100 }
        }
    }
}

/// Anneau de progression « données réunies », montré à la place du score
/// quand le moteur a refusé de conclure.
///
/// Volontairement distinct de `ScoreRing` : sa teinte ne dépend d'aucune
/// valeur — il n'y a précisément rien à juger — et son remplissage mesure
/// une collecte, pas une performance. Un anneau qui se remplit annonce une
/// progression, là où « Score indisponible » annonçait une panne.
struct ProgressRing: View {
    let fraction: Double
    var size: ScoreRing.Size = .large
    var caption = "réunis"

    @State private var animatedProgress: Double = 0
    @Environment(\.hcStaticRender) private var isStatic

    var body: some View {
        ZStack {
            Circle()
                .stroke(HCColor.insetFill, lineWidth: size.lineWidth)
            Circle()
                .trim(from: 0, to: isStatic ? fraction : animatedProgress)
                .stroke(HCColor.brand, style: StrokeStyle(lineWidth: size.lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(fraction.formatted(.percent.precision(.fractionLength(0))))
                    .font(size == .large ? .system(size: 34, weight: .bold, design: .rounded) : size.valueFont)
                    .monospacedDigit()
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(HCColor.secondaryText)
            }
        }
        .frame(width: size.diameter, height: size.diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(fraction.formatted(.percent.precision(.fractionLength(0)))) des données du score réunies")
        .onAppear {
            withAnimation(.easeOut(duration: 0.8)) { animatedProgress = fraction }
        }
        .onChange(of: fraction) { _, newValue in
            withAnimation(.easeOut(duration: 0.5)) { animatedProgress = newValue }
        }
    }
}

/// Barre de score 0-100 fine, teintée par l'état.
struct ScoreBar: View {
    let score: Double
    var height: CGFloat = 5
    /// Remplace la couleur d'état quand la barre mesure sans juger (la
    /// force d'une corrélation). `nil` garde l'état du score.
    var tint: Color? = nil

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(HCColor.insetFill)
                Capsule()
                    .fill(tint ?? HCState(score: score).color)
                    .frame(width: max(geo.size.width * min(max(score, 0), 100) / 100, score > 0 ? height : 0))
            }
        }
        .frame(height: height)
    }
}

#Preview("Anneaux") {
    HStack(spacing: 24) {
        ScoreRing(score: 82, size: .large)
        ScoreRing(score: 61, size: .medium)
        ScoreRing(score: 38, size: .small, caption: nil)
        ProgressRing(fraction: 0.35)
    }
    .padding()
}

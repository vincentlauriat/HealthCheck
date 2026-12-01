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

        var valueFontSize: CGFloat {
            switch self {
            case .large: return 44
            case .medium: return 32
            case .small: return 16
            }
        }

        /// La valeur au centre, à l'échelle de l'anneau : elle grossit avec
        /// lui, jamais plus, pour rester dans le cercle.
        func valueFont(scale: CGFloat, size: CGFloat? = nil) -> Font {
            .system(size: (size ?? valueFontSize) * scale, weight: .bold, design: .rounded)
        }
    }

    let score: Double
    /// Le nom du score, dit par VoiceOver avant la valeur (« Score de
    /// sommeil : 60 sur 100 »). Sans défaut : un anneau anonyme ne dit pas
    /// ce qu'il mesure.
    let label: String
    var size: Size = .medium
    /// Petit texte sous la valeur ; `nil` pour l'anneau `.small`.
    var caption: String? = "/ 100"
    /// Teinte imposée, quand un score élevé n'est pas une bonne nouvelle
    /// (l'effort : élevé veut dire intense). `nil` : l'état que le score
    /// mérite (70 / 50).
    var tint: Color? = nil

    @State private var animatedProgress: Double = 0
    @Environment(\.hcStaticRender) private var isStatic
    /// « Réduire les animations » : l'anneau se dessine d'emblée à sa valeur.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Suit la taille du texte, dans les bornes de `HCDynamicType.ringRange`.
    @ScaledMetric(relativeTo: .title) private var rawScale: CGFloat = 1

    private var scale: CGFloat { HCDynamicType.ringScale(rawScale) }
    private var lineWidth: CGFloat { size.lineWidth * scale }
    private var ringTint: Color { tint ?? HCState(score: score).color }
    private var progress: Double {
        HCMotion.ringProgress(target: score / 100, animated: animatedProgress,
                              isStatic: isStatic, reduceMotion: reduceMotion)
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(HCColor.insetFill, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(colors: [ringTint.opacity(0.55), ringTint], center: .center,
                                    startAngle: .degrees(0), endAngle: .degrees(360 * max(progress, 0.01))),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(Int(score.rounded()))")
                    .font(size.valueFont(scale: scale))
                    .monospacedDigit()
                if let caption, size != .small {
                    // Le cercle est borné, la légende aussi : réduite plutôt
                    // que coupée aux plus grandes tailles de texte.
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(HCColor.secondaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .padding(lineWidth)
        }
        .frame(width: size.diameter * scale, height: size.diameter * scale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.accessibilityText(label: label, score: score))
        .onAppear {
            withAnimation(HCMotion.animation(.easeOut(duration: 0.8), reduceMotion: reduceMotion)) {
                animatedProgress = score / 100
            }
        }
        .onChange(of: score) { _, newScore in
            withAnimation(HCMotion.animation(.easeOut(duration: 0.5), reduceMotion: reduceMotion)) {
                animatedProgress = newScore / 100
            }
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
    /// Le nom du score en préparation (« Forme du jour »).
    let label: String
    var size: ScoreRing.Size = .large
    var caption = "réunis"

    @State private var animatedProgress: Double = 0
    @Environment(\.hcStaticRender) private var isStatic
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title) private var rawScale: CGFloat = 1

    private var scale: CGFloat { HCDynamicType.ringScale(rawScale) }
    private var lineWidth: CGFloat { size.lineWidth * scale }

    var body: some View {
        ZStack {
            Circle()
                .stroke(HCColor.insetFill, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: HCMotion.ringProgress(target: fraction, animated: animatedProgress,
                                                         isStatic: isStatic, reduceMotion: reduceMotion))
                .stroke(HCColor.brand, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(fraction.formatted(.percent.precision(.fractionLength(0))))
                    .font(size.valueFont(scale: scale, size: size == .large ? 34 : nil))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(HCColor.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(lineWidth)
        }
        .frame(width: size.diameter * scale, height: size.diameter * scale)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.accessibilityText(label: label, fraction: fraction))
        .onAppear {
            withAnimation(HCMotion.animation(.easeOut(duration: 0.8), reduceMotion: reduceMotion)) {
                animatedProgress = fraction
            }
        }
        .onChange(of: fraction) { _, newValue in
            withAnimation(HCMotion.animation(.easeOut(duration: 0.5), reduceMotion: reduceMotion)) {
                animatedProgress = newValue
            }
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

extension ScoreRing {
    /// « Score de sommeil : 60 sur 100 ».
    static func accessibilityText(label: String, score: Double) -> String {
        "\(label) : \(Int(score.rounded())) sur 100"
    }
}

extension ProgressRing {
    /// « Forme du jour : score en préparation, 35 % des données réunies ».
    static func accessibilityText(label: String, fraction: Double) -> String {
        "\(label) : score en préparation, \(Int((fraction * 100).rounded())) % des données réunies"
    }
}

#Preview("Anneaux") {
    HStack(spacing: 24) {
        ScoreRing(score: 82, label: "Forme du jour", size: .large)
        ScoreRing(score: 61, label: "Score de sommeil", size: .medium)
        ScoreRing(score: 38, label: "Effort du jour", size: .small, caption: nil)
        ProgressRing(fraction: 0.35, label: "Forme du jour")
    }
    .padding()
}

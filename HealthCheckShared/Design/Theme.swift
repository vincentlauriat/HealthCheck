import SwiftUI

// Le système de design de l'app macOS. Une seule source pour l'espacement,
// les rayons, l'échelle typographique, les couleurs d'état et le chrome des
// cartes : aucune vue ne redéfinit ces choix localement.
//
// Trois règles tiennent l'ensemble :
// 1. Les titres de section sont petits (eyebrow) ; la grande typographie est
//    réservée aux chiffres et à une phrase par écran.
// 2. Les couleurs d'état (bon / vigilance / alerte) ne servent qu'à juger.
//    Une teinte de métrique (`MetricStyle.tint`) identifie, elle ne juge pas.
// 3. Une carte « héros » par écran porte un léger dégradé de sa couleur
//    d'état ; toutes les autres sont des surfaces plates à filet fin.

enum HCSpacing {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

enum HCRadius {
    static let card: CGFloat = 12
    static let inner: CGFloat = 8
}

enum HCLayout {
    /// Largeur de lecture maximale du contenu d'une section. Au-delà, les
    /// tuiles s'étirent et les lignes de texte deviennent illisibles.
    static let contentMaxWidth: CGFloat = 1180
#if os(macOS)
    static let windowMinWidth: CGFloat = 1000
    static let windowMinHeight: CGFloat = 680
    /// Largeur de la colonne « Aujourd'hui » de l'accueil et de la liste
    /// maître des séances.
    static let sideColumnWidth: CGFloat = 300
#else
    static let sideColumnWidth: CGFloat = 260
#endif
}

enum HCType {
#if os(macOS)
    // Le Mac n'a pas de Dynamic Type pour les apps tierces, et ses styles de
    // texte sont bien plus petits que ceux de l'iPhone : tailles fixes.
    /// Le chiffre héros d'un écran (poids, J−N, score).
    static let display = Font.system(size: 40, weight: .bold, design: .rounded)
    /// La valeur d'une tuile.
    static let metric = Font.system(size: 26, weight: .semibold, design: .rounded)
    /// La valeur d'une tuile compacte.
    static let metricSmall = Font.system(size: 19, weight: .semibold, design: .rounded)
#else
    // iPhone : des styles de texte, qui suivent la taille du texte choisie
    // dans Réglages (34 / 28 / 20 points à la taille par défaut).
    /// Le chiffre héros d'un écran (poids, J−N, score).
    static let display = Font.system(.largeTitle, design: .rounded, weight: .bold)
    /// La valeur d'une tuile.
    static let metric = Font.system(.title, design: .rounded, weight: .semibold)
    /// La valeur d'une tuile compacte.
    static let metricSmall = Font.system(.title3, design: .rounded, weight: .semibold)
#endif
    /// La phrase du jour.
    static let headline = Font.system(.title2, design: .default).weight(.semibold)
    /// Titre de carte ou de sous-section (jamais en capitales).
    static let sectionTitle = Font.title3.weight(.semibold)
    /// Petit libellé en capitales espacées : titres de section et de tuile.
    static let eyebrow = Font.caption.weight(.semibold)
}

/// Les quatre états qu'une valeur peut prendre quand on la juge.
enum HCState {
    case good, caution, alert, neutral

    /// Seuils communs à tous les scores 0-100 de l'app (forme, sommeil,
    /// composantes) : 70 et au-delà bon, 50 à 70 vigilance, en deçà alerte.
    init(score: Double) {
        switch score {
        case 70...: self = .good
        case 50..<70: self = .caution
        default: self = .alert
        }
    }

    init(severity: LoadAlert.Severity) {
        self = severity == .warning ? .caution : .neutral
    }

    /// Fraîcheur d'une synchronisation, mêmes seuils sur le Mac (pied de la
    /// barre latérale) et sur l'iPhone (envoi au Mac) : bon sous 36 h,
    /// vigilance sous 4 jours, alerte au-delà.
    init(syncAge age: TimeInterval) {
        self = age < 36 * 3600 ? .good : (age < 4 * 86_400 ? .caution : .alert)
    }

    var color: Color {
        switch self {
        case .good: return HCColor.good
        case .caution: return HCColor.caution
        case .alert: return HCColor.alert
        case .neutral: return HCColor.secondaryText
        }
    }
}

enum HCColor {
    /// Opacité de la teinte d'état au coin le plus dense d'une carte héros.
    static let heroTintOpacity = 0.14

    // Chaque jeton a quatre variantes : clair, sombre, et l'une et l'autre
    // avec « Augmenter le contraste ». Les valeurs claires sont plus sombres
    // que les couleurs système : un texte doit tenir 4,5:1 sur la carte, sur
    // le fond d'écran, sur un bloc encastré et sur la carte héros la plus
    // teintée (`ContrastTokensIOSTests`, `ContrastTokensMacTests`). Les
    // teintes restent les mêmes — vert, ambre, rouge, bleu-vert — seule leur
    // clarté bouge.

    /// Vert posé plutôt que le vert système, trop saturé à côté des teintes
    /// de métriques.
    static let goodValues = Token(light: 0x1A6E43, dark: 0x5CC785, lightHigh: 0x125834, darkHigh: 0x86E3AA)
    /// Ambre : en clair, un ambre brûlé ; l'orange vif ne tient pas même 3:1
    /// sur blanc.
    static let cautionValues = Token(light: 0x925300, dark: 0xFAB34D, lightHigh: 0x774300, darkHigh: 0xFFCD80)
    static let alertValues = Token(light: 0xB5262B, dark: 0xF87878, lightHigh: 0x941B20, darkHigh: 0xFFA3A3)
    /// La teinte de l'app : celle de l'entraînement, du plan et de la
    /// sélection. Un seul bleu-vert, jamais deux. Elle s'écrit en texte et
    /// teinte des contrôles : elle a donc le contraste d'un texte.
    static let brandValues = Token(light: 0x006B76, dark: 0x40C8E0, lightHigh: 0x00555E, darkHigh: 0x7FE0F0)
    /// Texte secondaire (sous-titres, unités, eyebrows) posé sur une carte ou
    /// sur l'écran. Le `.secondary` du système reste de mise dans les lignes
    /// de liste sélectionnables, où il suit la surbrillance.
    static let secondaryTextValues = Token(light: 0x606066, dark: 0xA4A4AB, lightHigh: 0x3C3C43, darkHigh: 0xD1D1D6)
    /// Les cinq zones cardiaques, de la plus basse à la plus haute. Repères
    /// graphiques (barre, pastille) : 3:1 sur la carte.
    static let zoneValues: [Token] = [
        Token(light: 0x007AFF, dark: 0x0A84FF, lightHigh: 0x0040DD, darkHigh: 0x409CFF),
        Token(light: 0x00848F, dark: 0x40C8E0, lightHigh: 0x006A73, darkHigh: 0x5DE6FF),
        Token(light: 0x9C7A00, dark: 0xFFD60A, lightHigh: 0x7A5E00, darkHigh: 0xFFE04D),
        Token(light: 0xC25E00, dark: 0xFF9F0A, lightHigh: 0x9E4A00, darkHigh: 0xFFB340),
        Token(light: 0xD70015, dark: 0xFF453A, lightHigh: 0xAD0011, darkHigh: 0xFF6961),
    ]

    static let good = goodValues.color
    static let caution = cautionValues.color
    static let alert = alertValues.color
    static let brand = brandValues.color
    static let secondaryText = secondaryTextValues.color
    static let zones: [Color] = zoneValues.map(\.color)

    /// Teintes de métrique (`MetricStyle`, pastilles d'icône, tracés) : elles
    /// identifient, elles ne jugent pas. Repères graphiques, donc 3:1 — sur la
    /// carte, l'écran, la fenêtre du Mac et le fond teinté de leur pastille
    /// (`IconBadge`, teinte à 13 %) — dans les quatre apparences. Les couleurs
    /// système claires (orange, menthe, cyan, sarcelle, vert, rouge…) restaient
    /// entre 1,9:1 et 3:1 : mêmes teintes, assombries en clair, éclaircies en
    /// sombre là où il le fallait (`ContrastTokensIOSTests`,
    /// `ContrastTokensMacTests`).
    enum Metric {
        static let orangeValues = Token(light: 0xAB6400, dark: 0xFF9F0A, lightHigh: 0x874F00, darkHigh: 0xFFBC54)
        static let mintValues = Token(light: 0x00837D, dark: 0x63E6E2, lightHigh: 0x006763, darkHigh: 0x92EEEB)
        static let cyanValues = Token(light: 0x247EA8, dark: 0x64D2FF, lightHigh: 0x1D6485, darkHigh: 0x92E0FF)
        static let tealValues = Token(light: 0x238091, dark: 0x40CBE0, lightHigh: 0x1C6673, darkHigh: 0x79DBE9)
        static let greenValues = Token(light: 0x23873D, dark: 0x30D158, lightHigh: 0x1C6B30, darkHigh: 0x6EDF8A)
        static let redValues = Token(light: 0xD93229, dark: 0xFF453A, lightHigh: 0xAD2821, darkHigh: 0xFF8F89)
        static let pinkValues = Token(light: 0xDB2749, dark: 0xFF3D64, lightHigh: 0xB01F3B, darkHigh: 0xFF8DA4)
        static let purpleValues = Token(light: 0xA44DD1, dark: 0xC364F3, lightHigh: 0x823DA4, darkHigh: 0xD797F7)
        static let indigoValues = Token(light: 0x5856D6, dark: 0x8685EC, lightHigh: 0x4B49B6, darkHigh: 0xAAA9F2)
        static let blueValues = Token(light: 0x0070EB, dark: 0x1E8EFF, lightHigh: 0x0059BA, darkHigh: 0x6CB5FF)
        static let brownValues = Token(light: 0x8B7251, dark: 0xAC8E68, lightHigh: 0x6E5A40, darkHigh: 0xC2AD91)
        static let grayValues = Token(light: 0x76767A, dark: 0x8F8F94, lightHigh: 0x5E5E61, darkHigh: 0xB0B0B3)
        /// La graisse : un magenta, loin de l'ambre « vigilance », du rouge
        /// d'alerte, du violet du poids et du cyan de la masse maigre.
        static let magentaValues = Token(light: 0xC2189B, dark: 0xF25CD4, lightHigh: 0x9C1279, darkHigh: 0xFF94E6)

        static let orange = orangeValues.color
        static let mint = mintValues.color
        static let cyan = cyanValues.color
        static let teal = tealValues.color
        static let green = greenValues.color
        static let red = redValues.color
        static let pink = pinkValues.color
        static let purple = purpleValues.color
        static let indigo = indigoValues.color
        static let blue = blueValues.color
        static let brown = brownValues.color
        static let gray = grayValues.color
        static let magenta = magentaValues.color

        /// Tous les jetons, nommés, pour les tests de contraste.
        static let all: [(name: String, token: Token)] = [
            ("orange", orangeValues), ("mint", mintValues), ("cyan", cyanValues), ("teal", tealValues),
            ("green", greenValues), ("red", redValues), ("pink", pinkValues), ("purple", purpleValues),
            ("indigo", indigoValues), ("blue", blueValues), ("brown", brownValues), ("gray", grayValues),
            ("magenta", magentaValues),
        ]
    }

    /// Phases de sommeil : profond (indigo sombre), REM (violet), léger
    /// (bleu clair). Empilées dans une même barre, elles doivent aussi se
    /// distinguer entre elles — ΔE ≥ 20 dans chaque apparence
    /// (`ContrastTokensMacTests.test_sleepPhases_stayApartFromEachOther`).
    enum Sleep {
        static let deepValues = Token(light: 0x3833A6, dark: 0x7F7BF6, lightHigh: 0x2B2785, darkHigh: 0xA09CFA)
        /// Le violet de `Metric.purpleValues`, sauf en sombre contrasté : D797F7
        /// y restait à ΔE 19,5 du profond (sous le seuil de 20), DA8EF8 donne 23,9.
        static let remValues = Token(light: 0xA44DD1, dark: 0xC364F3, lightHigh: 0x823DA4, darkHigh: 0xDA8EF8)
        static let coreValues = Token(light: 0x3D7BE0, dark: 0x73A2F5, lightHigh: 0x2F62B8, darkHigh: 0x9DBFFA)

        static let deep = deepValues.color
        static let rem = remValues.color
        static let core = coreValues.color

        /// Tous les jetons, nommés, pour les tests.
        static let all: [(name: String, token: Token)] = [
            ("profond", deepValues), ("REM", remValues), ("léger", coreValues),
        ]
    }

    /// Les quatre apparences qu'un jeton distingue.
    enum Variant: CaseIterable {
        case light, dark, lightHigh, darkHigh

#if os(macOS)
        /// L'apparence effective d'une vue ; « Augmenter le contraste »
        /// donne les deux apparences `accessibilityHighContrast…`.
        init(_ name: NSAppearance.Name?) {
            switch name {
            case .darkAqua?, .vibrantDark?: self = .dark
            case .accessibilityHighContrastAqua?, .accessibilityHighContrastVibrantLight?: self = .lightHigh
            case .accessibilityHighContrastDarkAqua?, .accessibilityHighContrastVibrantDark?: self = .darkHigh
            default: self = .light
            }
        }
#else
        init(_ traits: UITraitCollection) {
            let high = traits.accessibilityContrast == .high
            if traits.userInterfaceStyle == .dark {
                self = high ? .darkHigh : .dark
            } else {
                self = high ? .lightHigh : .light
            }
        }
#endif
    }

    /// Les quatre valeurs sRGB (`0xRRGGBB`) d'un jeton.
    struct Token {
        let light: UInt32
        let dark: UInt32
        let lightHigh: UInt32
        let darkHigh: UInt32

        func hex(_ variant: Variant) -> UInt32 {
            switch variant {
            case .light: return light
            case .dark: return dark
            case .lightHigh: return lightHigh
            case .darkHigh: return darkHigh
            }
        }

        var color: Color {
#if os(macOS)
            Color(nsColor: NSColor(name: nil) { appearance in
                let match = appearance.bestMatch(from: [.aqua, .darkAqua,
                                                        .accessibilityHighContrastAqua,
                                                        .accessibilityHighContrastDarkAqua])
                return HCColor.platformColor(hex(Variant(match)))
            })
#else
            Color(uiColor: UIColor { traits in HCColor.platformColor(hex(Variant(traits))) })
#endif
        }
    }

#if os(macOS)
    static let cardFill = Color(nsColor: .controlBackgroundColor)
    static let cardStroke = Color(nsColor: .separatorColor)
    static let insetFill = Color(nsColor: .quaternarySystemFill)
    /// Fond d'écran : la fenêtre macOS garde son fond par défaut.
    static let screenBackground = Color.clear


    static func platformColor(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
#else
    static let cardFill = Color(uiColor: .secondarySystemGroupedBackground)
    static let cardStroke = Color(uiColor: .separator)
    static let insetFill = Color(uiColor: .tertiarySystemFill)
    /// Fond d'écran : le fond groupé d'iOS, sur lequel les cartes ressortent.
    static let screenBackground = Color(uiColor: .systemGroupedBackground)


    static func platformColor(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
#endif
}

enum HCFormat {
    static let locale = Locale(identifier: "fr_FR")

    /// « samedi 29 novembre »
    static func longDate(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(locale))
    }

    /// « 29 nov. »
    static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).locale(locale))
    }

    /// « il y a 2 heures », « hier »
    static func relative(_ date: Date) -> String {
        date.formatted(.relative(presentation: .named).locale(locale))
    }

    static func capitalized(_ text: String) -> String {
        guard let first = text.first else { return text }
        return first.uppercased() + text.dropFirst()
    }
}

// MARK: - Rendu statique

private struct StaticRenderKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Vrai quand la vue est rendue hors écran (captures de développement) :
    /// les animations d'apparition n'ont alors pas lieu, et les anneaux
    /// doivent se dessiner directement à leur valeur finale.
    var hcStaticRender: Bool {
        get { self[StaticRenderKey.self] }
        set { self[StaticRenderKey.self] = newValue }
    }
}

// MARK: - Mise en page large

private struct WideLayoutKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Vrai quand l'écran qui contient la vue a la place de deux colonnes.
    /// Publié par `measuringWideLayout()` côté iOS ; toujours faux sur macOS.
    var isWideLayout: Bool {
        get { self[WideLayoutKey.self] }
        set { self[WideLayoutKey.self] = newValue }
    }
}

#if !os(macOS)
private struct HCScreenIOS: ViewModifier {
    @Environment(\.isWideLayout) private var isWide

    func body(content: Content) -> some View {
        content
            .padding(isWide ? HCSpacing.xl : HCSpacing.lg)
            .frame(maxWidth: HCLayout.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
    }
}
#endif

// MARK: - Chrome des cartes

private struct HCCardModifier: ViewModifier {
    var tint: Color?
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background {
                let shape = RoundedRectangle(cornerRadius: HCRadius.card, style: .continuous)
                shape.fill(HCColor.cardFill)
                if let tint {
                    shape.fill(
                        LinearGradient(colors: [tint.opacity(HCColor.heroTintOpacity), tint.opacity(0.02)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: HCRadius.card, style: .continuous)
                    .strokeBorder(HCColor.cardStroke, lineWidth: 1)
            )
    }
}

extension View {
    /// Surface plate : fond de contrôle, filet fin, pas d'ombre.
    func hcCard(padding: CGFloat = HCSpacing.lg) -> some View {
        modifier(HCCardModifier(tint: nil, padding: padding))
    }

    /// La carte héros d'un écran : même chrome, plus un dégradé discret de
    /// la couleur d'état qui la résume.
    func hcHeroCard(tint: Color, padding: CGFloat = HCSpacing.xl) -> some View {
        modifier(HCCardModifier(tint: tint, padding: padding))
    }

    /// Bloc encastré dans une carte (ligne de liste, séance prévue).
    func hcInset(padding: CGFloat = HCSpacing.md) -> some View {
        self.padding(padding)
            .background(HCColor.insetFill, in: RoundedRectangle(cornerRadius: HCRadius.inner, style: .continuous))
    }

    /// Mise en page commune à toutes les sections : défilement, marges,
    /// largeur de lecture bornée et centrée.
    func hcScreen() -> some View {
#if os(macOS)
        self.padding(HCSpacing.xl)
            .frame(maxWidth: HCLayout.contentMaxWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
#else
        modifier(HCScreenIOS())
#endif
    }

    /// Libellé en capitales espacées.
    func hcEyebrow() -> some View {
        self.font(HCType.eyebrow)
            .textCase(.uppercase)
            .tracking(0.8)
            .foregroundStyle(HCColor.secondaryText)
    }
}

/// Pastille d'icône teintée, le repère visuel d'une métrique ou d'une ligne.
struct IconBadge: View {
    let systemImage: String
    let tint: Color
    var size: CGFloat = 28

    /// Suit la taille du texte, bornée : la pastille accompagne un libellé,
    /// elle ne doit pas grossir plus vite que lui.
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    var body: some View {
        let side = size * HCDynamicType.badgeScale(scale)
        Image(systemName: systemImage)
            .font(.system(size: side * 0.5, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: side, height: side)
            .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: HCRadius.inner, style: .continuous))
    }
}

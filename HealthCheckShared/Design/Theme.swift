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
    /// Le chiffre héros d'un écran (poids, J−N, score).
    static let display = Font.system(size: 40, weight: .bold, design: .rounded)
    /// La valeur d'une tuile.
    static let metric = Font.system(size: 26, weight: .semibold, design: .rounded)
    /// La valeur d'une tuile compacte.
    static let metricSmall = Font.system(size: 19, weight: .semibold, design: .rounded)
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
        case .neutral: return .secondary
        }
    }
}

enum HCColor {
    /// Vert posé plutôt que le vert système, trop saturé à côté des teintes
    /// de métriques ; chaque variante garde un contraste suffisant sur fond
    /// clair comme sur fond sombre.
#if os(macOS)
    static let good = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.isDark ? NSColor(red: 0.36, green: 0.78, blue: 0.52, alpha: 1)
                          : NSColor(red: 0.16, green: 0.60, blue: 0.38, alpha: 1)
    })
    static let caution = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.isDark ? NSColor(red: 0.98, green: 0.70, blue: 0.30, alpha: 1)
                          : NSColor(red: 0.88, green: 0.54, blue: 0.08, alpha: 1)
    })
    static let alert = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.isDark ? NSColor(red: 0.96, green: 0.44, blue: 0.44, alpha: 1)
                          : NSColor(red: 0.82, green: 0.24, blue: 0.26, alpha: 1)
    })
    /// La teinte de l'app : celle de l'entraînement, du plan et de la
    /// sélection. Un seul bleu-vert, jamais deux.
    static let brand = Color.teal
    static let cardFill = Color(nsColor: .controlBackgroundColor)
    static let cardStroke = Color(nsColor: .separatorColor)
    static let insetFill = Color(nsColor: .quaternarySystemFill)
    /// Fond d'écran : la fenêtre macOS garde son fond par défaut.
    static let screenBackground = Color.clear
#else
    static let good = adaptive(light: (0.16, 0.60, 0.38), dark: (0.36, 0.78, 0.52))
    static let caution = adaptive(light: (0.88, 0.54, 0.08), dark: (0.98, 0.70, 0.30))
    static let alert = adaptive(light: (0.82, 0.24, 0.26), dark: (0.96, 0.44, 0.44))
    /// La teinte de l'app : celle de l'entraînement, du plan et de la
    /// sélection. Un seul bleu-vert, jamais deux.
    static let brand = Color.teal
    static let cardFill = Color(uiColor: .secondarySystemGroupedBackground)
    static let cardStroke = Color(uiColor: .separator)
    static let insetFill = Color(uiColor: .tertiarySystemFill)
    /// Fond d'écran : le fond groupé d'iOS, sur lequel les cartes ressortent.
    static let screenBackground = Color(uiColor: .systemGroupedBackground)

    private static func adaptive(light: (CGFloat, CGFloat, CGFloat),
                                 dark: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        })
    }
#endif
}

#if os(macOS)
private extension NSAppearance {
    var isDark: Bool {
        bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }
}
#endif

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
                        LinearGradient(colors: [tint.opacity(0.14), tint.opacity(0.02)],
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
            .foregroundStyle(.secondary)
    }
}

/// Pastille d'icône teintée, le repère visuel d'une métrique ou d'une ligne.
struct IconBadge: View {
    let systemImage: String
    let tint: Color
    var size: CGFloat = 28

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.13), in: RoundedRectangle(cornerRadius: HCRadius.inner, style: .continuous))
    }
}

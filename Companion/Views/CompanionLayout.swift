import SwiftUI

/// Mise en page selon la place réellement disponible.
///
/// Un iPhone pliable a deux écrans : l'extérieur, étroit comme un iPhone
/// classique, et l'intérieur, presque carré, assez large pour deux colonnes.
/// On ne teste jamais le modèle d'appareil : chaque écran mesure sa propre
/// largeur. La même règle sert donc un iPad, une fenêtre partagée, ou un
/// futur appareil, et la colonne de détail d'une `NavigationSplitView`
/// (plus étroite que l'écran) se décide sur sa largeur à elle.
enum CompanionLayout {
    /// En dessous, une seule colonne. Un iPhone classique en portrait fait
    /// 390 à 440 points de large ; deux cartes côte à côte demandent au
    /// moins 280 points chacune.
    static let wideMinimumWidth: CGFloat = 600
    /// À partir de cette largeur de fenêtre, la barre latérale reste ouverte.
    /// C'est la plus petite valeur qui laisse au détail au moins 600 points à
    /// côté d'une barre d'environ 320 points (Duo déplié en paysage, ~951).
    static let sidebarVisibleMinimumWidth: CGFloat = 900
    static let spacing: CGFloat = 18

    /// Assez de place pour deux colonnes.
    static func isWide(width: CGFloat) -> Bool {
        width >= wideMinimumWidth
    }

    /// La navigation qui convient à une fenêtre de cette largeur.
    static func shell(width: CGFloat) -> CompanionShell {
        guard isWide(width: width) else { return .tabs }
        return .sidebar(visibleByDefault: width >= sidebarVisibleMinimumWidth)
    }
}

/// La forme de la navigation : des onglets, ou une barre latérale ouverte
/// d'emblée ou repliée derrière un bouton.
enum CompanionShell: Equatable {
    case tabs
    case sidebar(visibleByDefault: Bool)
}

/// Mesure la largeur de la vue et publie `isWideLayout` pour son contenu.
private struct WideLayoutReader: ViewModifier {
    @State private var isWide = false

    func body(content: Content) -> some View {
        content
            .environment(\.isWideLayout, isWide)
            .onGeometryChange(for: Bool.self) { proxy in
                CompanionLayout.isWide(width: proxy.size.width)
            } action: { wide in
                isWide = wide
            }
    }
}

extension View {
    /// À poser sur la vue racine d'un écran (son `ScrollView`, en général).
    func measuringWideLayout() -> some View {
        modifier(WideLayoutReader())
    }
}

/// Deux colonnes quand la place le permet, une seule sinon, dans l'ordre :
/// d'abord `leading`, puis `trailing`. Plier ou déplier le téléphone ne
/// change que la disposition, jamais le contenu.
struct AdaptiveColumns<Leading: View, Trailing: View>: View {
    @Environment(\.isWideLayout) private var isWide
    private let leading: Leading
    private let trailing: Trailing

    init(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) {
        self.leading = leading()
        self.trailing = trailing()
    }

    var body: some View {
        if isWide {
            HStack(alignment: .top, spacing: CompanionLayout.spacing) {
                VStack(alignment: .leading, spacing: CompanionLayout.spacing) { leading }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                VStack(alignment: .leading, spacing: CompanionLayout.spacing) { trailing }
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        } else {
            VStack(alignment: .leading, spacing: CompanionLayout.spacing) {
                leading
                trailing
            }
        }
    }
}

/// L'une ou l'autre vue selon la largeur mesurée plus haut par
/// `measuringWideLayout()`.
struct WideOrNarrow<Wide: View, Narrow: View>: View {
    @Environment(\.isWideLayout) private var isWide
    private let wide: Wide
    private let narrow: Narrow

    init(@ViewBuilder wide: () -> Wide, @ViewBuilder narrow: () -> Narrow) {
        self.wide = wide()
        self.narrow = narrow()
    }

    var body: some View {
        if isWide { wide } else { narrow }
    }
}

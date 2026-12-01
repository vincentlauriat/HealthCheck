import SwiftUI

/// Mise en page selon la place réellement disponible.
///
/// Un iPhone pliable a deux écrans : l'extérieur, étroit comme un iPhone
/// classique, et l'intérieur, presque carré, assez large pour deux colonnes.
/// On ne teste jamais le modèle d'appareil : chaque écran mesure sa propre
/// largeur. La même règle sert donc un futur iPhone d'une autre taille, et
/// la colonne de détail d'une `NavigationSplitView`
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

/// Vrai une fois la largeur mesurée par `measuringWideLayout()`.
private struct WideLayoutMeasuredKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var isWideLayoutMeasured: Bool {
        get { self[WideLayoutMeasuredKey.self] }
        set { self[WideLayoutMeasuredKey.self] = newValue }
    }
}

/// Mesure la largeur de la vue et publie `isWideLayout` pour son contenu.
/// Tant que la largeur n'est pas mesurée, la valeur est inconnue :
/// `WideOrNarrow` ne rend alors ni l'une ni l'autre mise en page, plutôt
/// qu'une mise en page étroite aussitôt remplacée (qui pousserait puis
/// retirerait la séance choisie en arrivant sur un écran large).
private struct WideLayoutReader: ViewModifier {
    @State private var isWide: Bool?

    func body(content: Content) -> some View {
        content
            .environment(\.isWideLayout, isWide ?? false)
            .environment(\.isWideLayoutMeasured, isWide != nil)
            // Une passe de mise en page à 0 point (la colonne de détail d'une
            // vue scindée qu'on vient de créer, après une rotation) n'est pas
            // une mesure : la prendre pour un écran étroit poussait la séance
            // choisie, poussée qui restait ensuite par-dessus les deux volets.
            .onGeometryChange(for: Bool?.self) { proxy in
                proxy.size.width > 0 ? CompanionLayout.isWide(width: proxy.size.width) : nil
            } action: { wide in
                if let wide { isWide = wide }
            }
    }
}

extension View {
    /// À poser sur la vue racine d'un écran (son `ScrollView`, en général).
    func measuringWideLayout() -> some View {
        modifier(WideLayoutReader())
    }
}

/// L'une ou l'autre vue selon la largeur mesurée plus haut par
/// `measuringWideLayout()` ou `scrollMemory` ; aucune des deux avant la
/// mesure.
struct WideOrNarrow<Wide: View, Narrow: View>: View {
    @Environment(\.isWideLayout) private var isWide
    @Environment(\.isWideLayoutMeasured) private var isMeasured
    private let wide: Wide
    private let narrow: Narrow

    init(@ViewBuilder wide: () -> Wide, @ViewBuilder narrow: () -> Narrow) {
        self.wide = wide()
        self.narrow = narrow()
    }

    var body: some View {
        if !isMeasured {
            Color.clear
        } else if isWide {
            wide
        } else {
            narrow
        }
    }
}

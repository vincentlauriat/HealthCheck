import SwiftUI

/// Un bloc d'écran auquel le défilement peut revenir.
///
/// Tourner ou plier le téléphone reconstruit l'écran : on passe des onglets à
/// la barre latérale, la `ScrollView` repart de zéro et un `@State` n'y survit
/// pas. Ce qui survit est la `SceneStorage` — on y garde donc le bloc en tête
/// d'écran, et on y revient.
///
/// Les deux mises en page n'ont pas forcément les mêmes blocs (sur l'Accueil
/// large, « Aujourd'hui » vit dans la même rangée que la forme du jour) :
/// `resolved(wide:)` donne le bloc qui tient lieu de celui-ci dans l'autre.
protocol CompanionScrollAnchor: RawRepresentable, Hashable where RawValue == String {
    func resolved(wide: Bool) -> Self
}

extension CompanionScrollAnchor {
    /// Le bloc où revenir pour une valeur gardée en scène ; `nil` quand rien
    /// n'est gardé ou que la valeur est inconnue (bloc renommé depuis).
    static func restored(from rawValue: String?, wide: Bool) -> Self? {
        rawValue.flatMap(Self.init(rawValue:))?.resolved(wide: wide)
    }

    /// Ce que la scène doit garder quand la position de défilement change.
    /// Rien n'est écrit avant la restauration (le premier rendu écraserait la
    /// valeur gardée), et un `nil` venu du système (contenu reconstruit)
    /// n'efface jamais le bloc gardé.
    static func valueToStore(after newPosition: Self?, restored: Bool, stored: String?) -> String? {
        guard restored, let newPosition else { return stored }
        return newPosition.rawValue
    }
}

/// Mesure la largeur de l'écran, publie `isWideLayout` et
/// `isWideLayoutMeasured` pour son contenu — comme `measuringWideLayout()` —
/// et garde le bloc en tête dans la scène.
///
/// Avant la mesure, l'écran est rendu transparent : les écrans lisent
/// `isWideLayout` directement, et sur un écran large ils montreraient sinon
/// leur mise en page étroite pendant une image.
private struct ScrollMemory<Anchor: CompanionScrollAnchor>: ViewModifier {
    let isReady: Bool
    @SceneStorage private var stored: String?
    @State private var position: Anchor?
    /// `nil` tant que la largeur n'a pas été mesurée.
    @State private var isWide: Bool?
    /// Faux tant que la position gardée n'a pas été rendue. Rien n'est
    /// enregistré avant : le premier rendu (étroit, ou « Calcul en cours… »)
    /// écraserait sinon la valeur gardée par son premier bloc.
    @State private var hasRestored = false

    init(key: String, isReady: Bool) {
        _stored = SceneStorage(key)
        self.isReady = isReady
    }

    func body(content: Content) -> some View {
        content
            .scrollPosition(id: $position, anchor: .top)
            .environment(\.isWideLayout, isWide ?? false)
            .environment(\.isWideLayoutMeasured, isWide != nil)
            .opacity(isWide == nil ? 0 : 1)
            .onGeometryChange(for: Bool.self) { proxy in
                CompanionLayout.isWide(width: proxy.size.width)
            } action: { wide in
                isWide = wide
                if hasRestored {
                    // Le détail s'élargit quand la barre latérale se ferme :
                    // le bloc courant, traduit dans la nouvelle mise en page.
                    position = position?.resolved(wide: wide)
                } else {
                    restoreIfPossible()
                }
            }
            // Les blocs n'existent qu'une fois les données chargées ; avant,
            // il n'y a nulle part où revenir.
            .onChange(of: isReady, initial: true) { _, _ in restoreIfPossible() }
            .onChange(of: position) { _, newPosition in
                stored = Anchor.valueToStore(after: newPosition, restored: hasRestored, stored: stored)
            }
    }

    private func restoreIfPossible() {
        guard !hasRestored, isReady, let isWide else { return }
        position = Anchor.restored(from: stored, wide: isWide)
        hasRestored = true
    }
}

extension View {
    /// À poser sur la `ScrollView` d'un écran, à la place de
    /// `measuringWideLayout()`. Le contenu porte `.scrollTargetLayout()` sur
    /// sa pile principale et `.id(Anchor.x)` sur chacun de ses enfants
    /// directs ; `key` est propre à l'écran (`CompanionSceneStorage.scroll`) ;
    /// `isReady` dit quand ces blocs existent (données chargées).
    func scrollMemory<Anchor: CompanionScrollAnchor>(_ anchor: Anchor.Type, key: String,
                                                     isReady: Bool) -> some View {
        modifier(ScrollMemory<Anchor>(key: key, isReady: isReady))
    }
}

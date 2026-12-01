import SwiftUI

/// Le mouvement de l'interface, soumis à « Réduire les animations ».
enum HCMotion {
    /// L'animation à jouer, ou `nil` quand le réglage demande de s'en
    /// passer : le changement d'état a lieu, d'un coup.
    static func animation(_ base: Animation, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : base
    }

    /// Le remplissage à dessiner d'un anneau : sa valeur finale d'emblée en
    /// rendu statique ou sous « Réduire les animations », la valeur animée
    /// sinon.
    static func ringProgress(target: Double, animated: Double, isStatic: Bool, reduceMotion: Bool) -> Double {
        isStatic || reduceMotion ? target : animated
    }
}

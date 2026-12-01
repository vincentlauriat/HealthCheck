import Foundation

/// Rapport de contraste WCAG 2.x entre deux couleurs, sans dépendre de
/// SwiftUI : les tests de jetons (iOS et macOS) résolvent les couleurs
/// eux-mêmes et ne passent ici que des composantes sRGB.
///
/// Seuils retenus par l'app : 4,5:1 pour du texte, 3:1 pour un graphique
/// (anneau, barre, pastille) ou un texte de grande taille.
enum HCContrast {
    /// Une couleur sRGB, composantes 0…1, avec son opacité.
    struct RGBA: Equatable {
        var red: Double
        var green: Double
        var blue: Double
        var alpha: Double = 1

        init(red: Double, green: Double, blue: Double, alpha: Double = 1) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }

        /// `0xRRGGBB`.
        init(hex: UInt32, alpha: Double = 1) {
            self.init(red: Double((hex >> 16) & 0xFF) / 255,
                      green: Double((hex >> 8) & 0xFF) / 255,
                      blue: Double(hex & 0xFF) / 255,
                      alpha: alpha)
        }
    }

    static let textMinimum = 4.5
    static let graphicMinimum = 3.0

    /// `foreground` posé sur `background` (opaque) : une couleur
    /// semi-transparente — `secondaryLabel` d'iOS, une teinte à 14 % — se
    /// mélange au fond avant toute mesure.
    static func composite(_ foreground: RGBA, over background: RGBA) -> RGBA {
        let a = foreground.alpha
        return RGBA(red: foreground.red * a + background.red * (1 - a),
                    green: foreground.green * a + background.green * (1 - a),
                    blue: foreground.blue * a + background.blue * (1 - a))
    }

    /// Luminance relative WCAG d'une couleur opaque.
    static func relativeLuminance(_ color: RGBA) -> Double {
        func linear(_ c: Double) -> Double {
            c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
    }

    /// Rapport de contraste (1…21) de `foreground` sur `background`. Le
    /// premier plan est d'abord composé sur le fond, qui est supposé opaque.
    static func ratio(_ foreground: RGBA, on background: RGBA) -> Double {
        let opaqueBackground = RGBA(red: background.red, green: background.green, blue: background.blue)
        let front = composite(foreground, over: opaqueBackground)
        let l1 = relativeLuminance(front)
        let l2 = relativeLuminance(opaqueBackground)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }
}

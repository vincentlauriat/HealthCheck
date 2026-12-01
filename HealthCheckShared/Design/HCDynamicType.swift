import CoreGraphics

/// Bornes du grossissement des éléments graphiques qui accompagnent le texte
/// (anneaux, pastilles). Le texte, lui, suit la taille choisie sans borne ;
/// un anneau de 150 points multiplié par trois ne tiendrait plus dans un
/// iPhone.
enum HCDynamicType {
    /// Facteur d'un anneau de score : de 0,85 (texte très petit) à 1,5.
    static let ringRange: ClosedRange<CGFloat> = 0.85...1.5
    /// Facteur d'une pastille d'icône : de 0,85 à 1,6.
    static let badgeRange: ClosedRange<CGFloat> = 0.85...1.6

    /// `raw` : le facteur brut d'un `@ScaledMetric` de base 1.
    static func ringScale(_ raw: CGFloat) -> CGFloat {
        clamp(raw, to: ringRange)
    }

    static func badgeScale(_ raw: CGFloat) -> CGFloat {
        clamp(raw, to: badgeRange)
    }

    private static func clamp(_ value: CGFloat, to range: ClosedRange<CGFloat>) -> CGFloat {
        guard value.isFinite else { return 1 }
        return min(max(value, range.lowerBound), range.upperBound)
    }
}

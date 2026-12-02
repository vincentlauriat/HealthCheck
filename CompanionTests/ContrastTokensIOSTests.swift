import SwiftUI
import UIKit
import XCTest
@testable import HealthCheckCompanion

/// Contraste des jetons de couleur de l'iPhone, mesuré sur chaque surface où
/// ils se posent, dans les quatre apparences : clair, sombre, et l'une et
/// l'autre avec « Augmenter le contraste ».
final class ContrastTokensIOSTests: XCTestCase {
    private typealias RGBA = HCContrast.RGBA

    private struct Appearance {
        let name: String
        let traits: UITraitCollection
    }

    private let appearances: [Appearance] = [
        Appearance(name: "clair", traits: UITraitCollection { $0.userInterfaceStyle = .light }),
        Appearance(name: "sombre", traits: UITraitCollection { $0.userInterfaceStyle = .dark }),
        Appearance(name: "clair contrasté", traits: UITraitCollection {
            $0.userInterfaceStyle = .light
            $0.accessibilityContrast = .high
        }),
        Appearance(name: "sombre contrasté", traits: UITraitCollection {
            $0.userInterfaceStyle = .dark
            $0.accessibilityContrast = .high
        }),
    ]

    private func rgba(_ color: Color, _ traits: UITraitCollection) -> RGBA {
        let resolved = UIColor(color).resolvedColor(with: traits)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        return RGBA(red: Double(r), green: Double(g), blue: Double(b), alpha: Double(a))
    }

    /// Les fonds sur lesquels un texte de l'app peut se poser : la carte,
    /// l'écran, un bloc encastré dans une carte, et la carte héros à son
    /// dégradé le plus dense (teinte d'état à 14 % sur la carte).
    private func surfaces(_ traits: UITraitCollection) -> [(String, RGBA)] {
        let card = rgba(HCColor.cardFill, traits)
        var result: [(String, RGBA)] = [
            ("carte", card),
            ("écran", rgba(HCColor.screenBackground, traits)),
            ("encastré", HCContrast.composite(rgba(HCColor.insetFill, traits), over: card)),
        ]
        for (name, tint) in heroTints {
            var wash = rgba(tint, traits)
            wash.alpha = HCColor.heroTintOpacity
            result.append(("héros \(name)", HCContrast.composite(wash, over: card)))
        }
        return result
    }

    private let heroTints: [(String, Color)] = [
        ("bon", HCColor.good), ("vigilance", HCColor.caution), ("alerte", HCColor.alert), ("marque", HCColor.brand),
    ]

    /// Jetons qui s'écrivent en texte : 4,5:1 partout.
    private let textTokens: [(String, Color)] = [
        ("good", HCColor.good), ("caution", HCColor.caution), ("alert", HCColor.alert),
        ("brand", HCColor.brand), ("secondaryText", HCColor.secondaryText),
    ]

    func test_textTokens_reachTextContrastOnEverySurface_inEveryAppearance() {
        for appearance in appearances {
            for (surfaceName, surface) in surfaces(appearance.traits) {
                for (tokenName, token) in textTokens {
                    let ratio = HCContrast.ratio(rgba(token, appearance.traits), on: surface)
                    XCTAssertGreaterThanOrEqual(
                        ratio, HCContrast.textMinimum,
                        "\(tokenName) sur \(surfaceName) (\(appearance.name)) : \(String(format: "%.2f", ratio)):1")
                }
            }
        }
    }

    /// « Augmenter le contraste » doit changer quelque chose : chaque jeton
    /// contrasté gagne sur la carte par rapport à sa version ordinaire.
    func test_increasedContrast_strengthensEveryTextToken() {
        for (normal, high) in [(appearances[0], appearances[2]), (appearances[1], appearances[3])] {
            for (tokenName, token) in textTokens {
                let base = HCContrast.ratio(rgba(token, normal.traits), on: rgba(HCColor.cardFill, normal.traits))
                let boosted = HCContrast.ratio(rgba(token, high.traits), on: rgba(HCColor.cardFill, high.traits))
                XCTAssertGreaterThan(boosted, base, "\(tokenName) (\(high.name))")
            }
        }
    }

    /// Zones cardiaques : leur couleur est un repère graphique (pastille,
    /// barre), 3:1 sur la carte.
    func test_zoneColours_reachGraphicContrastOnTheCard() {
        for appearance in appearances {
            let card = rgba(HCColor.cardFill, appearance.traits)
            for (index, color) in ZoneBars.colors.enumerated() {
                let ratio = HCContrast.ratio(rgba(color, appearance.traits), on: card)
                XCTAssertGreaterThanOrEqual(
                    ratio, HCContrast.graphicMinimum,
                    "Zone \(index + 1) (\(appearance.name)) : \(String(format: "%.2f", ratio)):1")
            }
        }
    }

    // MARK: - Teintes de métrique

    /// Une teinte de métrique se pose en glyphe sur la carte, sur l'écran, et
    /// sur le fond de sa pastille (`IconBadge` : la teinte à 13 % sur la
    /// carte). Repère graphique : 3:1 partout.
    private func metricSurfaces(_ tint: RGBA, _ traits: UITraitCollection) -> [(String, RGBA)] {
        let card = rgba(HCColor.cardFill, traits)
        var wash = tint
        wash.alpha = 0.13
        return [("carte", card), ("écran", rgba(HCColor.screenBackground, traits)),
                ("pastille", HCContrast.composite(wash, over: card))]
    }

    private func assertGraphicContrast(_ name: String, _ color: Color, _ appearance: Appearance,
                                       file: StaticString = #filePath, line: UInt = #line) {
        let tint = rgba(color, appearance.traits)
        for (surfaceName, surface) in metricSurfaces(tint, appearance.traits) {
            let ratio = HCContrast.ratio(tint, on: surface)
            XCTAssertGreaterThanOrEqual(ratio, HCContrast.graphicMinimum,
                                        "\(name) sur \(surfaceName) (\(appearance.name)) : \(String(format: "%.2f", ratio)):1",
                                        file: file, line: line)
        }
    }

    func test_metricStyleTints_reachGraphicContrast_inEveryAppearance() {
        for appearance in appearances {
            for style in MetricStyle.all {
                assertGraphicContrast(style.title, style.tint, appearance)
            }
        }
    }

    /// Les jetons eux-mêmes, dans les quatre apparences.
    func test_metricTokens_reachGraphicContrast_inEveryAppearance() {
        for appearance in appearances {
            for (name, token) in HCColor.Metric.all {
                assertGraphicContrast(name, token.color, appearance)
            }
        }
    }

    /// Les trois phases de sommeil, dans les quatre apparences.
    func test_sleepTokens_reachGraphicContrast_inEveryAppearance() {
        for appearance in appearances {
            for (name, token) in HCColor.Sleep.all {
                assertGraphicContrast(name, token.color, appearance)
            }
        }
    }
}

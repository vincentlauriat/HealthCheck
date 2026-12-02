import AppKit
import SwiftUI
import XCTest
@testable import HealthCheck

/// Contraste des jetons de couleur du Mac, mesuré sur chaque surface où ils
/// se posent, dans les quatre apparences : clair, sombre, et l'une et
/// l'autre avec « Augmenter le contraste ».
///
/// `NSAppearance(named: .accessibilityHighContrastAqua)` rend une apparence
/// Aqua ordinaire : un test ne peut pas fabriquer l'apparence contrastée que
/// le système donne aux fenêtres. Les variantes contrastées sont donc lues
/// dans les valeurs du jeton (`Token.hex`), posées sur les fonds de
/// l'apparence de base ; le choix de la variante d'après le nom de
/// l'apparence est testé à part.
final class ContrastTokensMacTests: XCTestCase {
    private typealias RGBA = HCContrast.RGBA

    private let appearances: [(String, HCColor.Variant, NSAppearance.Name)] = [
        ("clair", .light, .aqua), ("sombre", .dark, .darkAqua),
        ("clair contrasté", .lightHigh, .aqua),
        ("sombre contrasté", .darkHigh, .darkAqua),
    ]

    private func rgba(_ token: HCColor.Token, _ variant: HCColor.Variant, _ name: NSAppearance.Name) -> RGBA {
        switch variant {
        // Clair et sombre : la couleur SwiftUI résolue, ce qui vérifie aussi
        // son fournisseur dynamique.
        case .light, .dark: return rgba(token.color, name)
        case .lightHigh, .darkHigh: return RGBA(hex: token.hex(variant))
        }
    }

    func test_variant_followsTheEffectiveAppearanceName() {
        XCTAssertEqual(HCColor.Variant(.aqua), .light)
        XCTAssertEqual(HCColor.Variant(.darkAqua), .dark)
        XCTAssertEqual(HCColor.Variant(.accessibilityHighContrastAqua), .lightHigh)
        XCTAssertEqual(HCColor.Variant(.accessibilityHighContrastDarkAqua), .darkHigh)
        XCTAssertEqual(HCColor.Variant(nil), .light)
    }

    private func rgba(_ color: NSColor, _ name: NSAppearance.Name) -> RGBA {
        var result = RGBA(red: 0, green: 0, blue: 0)
        NSAppearance(named: name)!.performAsCurrentDrawingAppearance {
            let c = color.usingColorSpace(.sRGB)!
            result = RGBA(red: Double(c.redComponent), green: Double(c.greenComponent),
                          blue: Double(c.blueComponent), alpha: Double(c.alphaComponent))
        }
        return result
    }

    private func rgba(_ color: Color, _ name: NSAppearance.Name) -> RGBA {
        rgba(NSColor(color), name)
    }

    private let heroTints: [(String, HCColor.Token)] = [
        ("bon", HCColor.goodValues), ("vigilance", HCColor.cautionValues),
        ("alerte", HCColor.alertValues), ("marque", HCColor.brandValues),
    ]

    /// La carte, le fond de fenêtre (l'écran du Mac est transparent), un
    /// bloc encastré, et la carte héros à son dégradé le plus dense.
    private func surfaces(_ variant: HCColor.Variant, _ name: NSAppearance.Name) -> [(String, RGBA)] {
        let card = rgba(HCColor.cardFill, name)
        var result: [(String, RGBA)] = [
            ("carte", card),
            ("fenêtre", rgba(NSColor.windowBackgroundColor, name)),
            ("encastré", HCContrast.composite(rgba(HCColor.insetFill, name), over: card)),
        ]
        for (tintName, tint) in heroTints {
            var wash = rgba(tint, variant, name)
            wash.alpha = HCColor.heroTintOpacity
            result.append(("héros \(tintName)", HCContrast.composite(wash, over: card)))
        }
        return result
    }

    private let textTokens: [(String, HCColor.Token)] = [
        ("good", HCColor.goodValues), ("caution", HCColor.cautionValues), ("alert", HCColor.alertValues),
        ("brand", HCColor.brandValues), ("secondaryText", HCColor.secondaryTextValues),
    ]

    func test_textTokens_reachTextContrastOnEverySurface_inEveryAppearance() {
        for (appearanceName, variant, name) in appearances {
            for (surfaceName, surface) in surfaces(variant, name) {
                for (tokenName, token) in textTokens {
                    let ratio = HCContrast.ratio(rgba(token, variant, name), on: surface)
                    XCTAssertGreaterThanOrEqual(
                        ratio, HCContrast.textMinimum,
                        "\(tokenName) sur \(surfaceName) (\(appearanceName)) : \(String(format: "%.2f", ratio)):1")
                }
            }
        }
    }

    func test_increasedContrast_strengthensEveryTextToken() {
        for (normal, high, name) in [(HCColor.Variant.light, HCColor.Variant.lightHigh, NSAppearance.Name.aqua),
                                     (.dark, .darkHigh, .darkAqua)] {
            let card = rgba(HCColor.cardFill, name)
            for (tokenName, token) in textTokens {
                let base = HCContrast.ratio(rgba(token, normal, name), on: card)
                let boosted = HCContrast.ratio(rgba(token, high, name), on: card)
                XCTAssertGreaterThan(boosted, base, "\(tokenName) (\(high))")
            }
        }
    }

    func test_zoneColours_reachGraphicContrastOnTheCard() {
        for (appearanceName, variant, name) in appearances {
            let card = rgba(HCColor.cardFill, name)
            for (index, token) in HCColor.zoneValues.enumerated() {
                let ratio = HCContrast.ratio(rgba(token, variant, name), on: card)
                XCTAssertGreaterThanOrEqual(
                    ratio, HCContrast.graphicMinimum,
                    "Zone \(index + 1) (\(appearanceName)) : \(String(format: "%.2f", ratio)):1")
            }
        }
    }

    // MARK: - Teintes de métrique

    /// Glyphe sur la carte, sur le fond de fenêtre, et sur le fond de sa
    /// pastille (`IconBadge` : la teinte à 13 % sur la carte) : 3:1.
    private func assertGraphicContrast(_ label: String, _ tint: RGBA, _ appearanceName: String,
                                       _ name: NSAppearance.Name,
                                       file: StaticString = #filePath, line: UInt = #line) {
        let card = rgba(HCColor.cardFill, name)
        var wash = tint
        wash.alpha = 0.13
        let surfaces: [(String, RGBA)] = [("carte", card), ("fenêtre", rgba(NSColor.windowBackgroundColor, name)),
                                          ("pastille", HCContrast.composite(wash, over: card))]
        for (surfaceName, surface) in surfaces {
            let ratio = HCContrast.ratio(tint, on: surface)
            XCTAssertGreaterThanOrEqual(ratio, HCContrast.graphicMinimum,
                                        "\(label) sur \(surfaceName) (\(appearanceName)) : \(String(format: "%.2f", ratio)):1",
                                        file: file, line: line)
        }
    }

    /// Les styles tels que les écrans les emploient, résolus en clair et en
    /// sombre.
    func test_metricStyleTints_reachGraphicContrast() {
        for (appearanceName, name) in [("clair", NSAppearance.Name.aqua), ("sombre", .darkAqua)] {
            for style in MetricStyle.all {
                assertGraphicContrast(style.title, rgba(style.tint, name), appearanceName, name)
            }
        }
    }

    /// Les jetons eux-mêmes, dans les quatre apparences (variantes
    /// contrastées lues dans `Token.hex`, comme pour les jetons de texte).
    func test_metricTokens_reachGraphicContrast_inEveryAppearance() {
        for (appearanceName, variant, name) in appearances {
            for (tokenName, token) in HCColor.Metric.all {
                assertGraphicContrast(tokenName, rgba(token, variant, name), appearanceName, name)
            }
        }
    }
}

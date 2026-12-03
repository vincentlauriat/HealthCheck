import XCTest
import SwiftUI
@testable import HealthCheckCompanion

/// Chaque widget se dessine pour un résumé complet, vide ou non concluant, en
/// clair et en sombre. Les images vont dans `NSTemporaryDirectory()/widgets/`
/// pour être regardées.
@MainActor
final class WidgetRenderTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 818_000_000)

    private var full: WidgetSnapshot {
        WidgetSnapshot(version: WidgetSnapshot.currentVersion, generatedAt: now.addingTimeInterval(-3600),
                       readiness: .init(score: 78, label: "Bonne forme", isConclusive: true),
                       night: .init(night: now.addingTimeInterval(-86_400), asleepHours: 7.2, deepHours: 1.1,
                                    remHours: 1.6, coreHours: 4.5, score: 82),
                       weight: .init(day: now.addingTimeInterval(-7200), kg: 87.8,
                                     headline: "87,8 kg, poids en baisse : \u{2212}0,30 kg par semaine."),
                       lastSync: now.addingTimeInterval(-7200))
    }

    private var inconclusive: WidgetSnapshot {
        WidgetSnapshot(version: WidgetSnapshot.currentVersion, generatedAt: now,
                       readiness: .init(score: 90, label: "Excellente forme", isConclusive: false),
                       night: nil, weight: nil, lastSync: nil)
    }

    func test_render_allFamilies_lightAndDark() throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("widgets")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let cases: [(String, WidgetSnapshot?)] = [("full", full), ("empty", nil), ("inconclusive", inconclusive)]
        for (name, snapshot) in cases {
            let entry = HCWidgetEntry(date: now, snapshot: snapshot)
            let views: [(String, CGSize, AnyView)] = [
                ("forme", CGSize(width: 170, height: 170), AnyView(FormeWidgetView(entry: entry))),
                ("nuit", CGSize(width: 170, height: 170), AnyView(NuitWidgetView(entry: entry))),
                ("aujourdhui", CGSize(width: 364, height: 170), AnyView(AujourdhuiWidgetView(entry: entry))),
                ("circular", CGSize(width: 76, height: 76), AnyView(CircularFormeView(entry: entry))),
                ("rectangular", CGSize(width: 172, height: 76), AnyView(RectangularFormeNuitView(entry: entry))),
            ]
            for (kind, size, view) in views {
                for scheme in [ColorScheme.light, .dark] {
                    let renderer = ImageRenderer(content: view
                        .padding(16)
                        .frame(width: size.width, height: size.height)
                        .background(HCColor.cardFill)
                        .environment(\.colorScheme, scheme)
                        .environment(\.locale, Locale(identifier: "fr_FR")))
                    renderer.scale = 3
                    let image = try XCTUnwrap(renderer.uiImage, "\(kind) \(name) \(scheme)")
                    XCTAssertEqual(image.size, size, "\(kind) \(name)")
                    try image.pngData()?.write(to: directory.appendingPathComponent("\(kind)-\(name)-\(scheme).png"))
                }
            }
        }
    }
}

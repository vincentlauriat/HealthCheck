#if DEBUG
import AppKit
import SwiftUI

/// Mode capture des builds de développement : lancé avec
/// `HC_SNAPSHOT_DIR=/un/dossier`, l'app rend chaque section avec la base
/// locale, en clair et en sombre, écrit les PNG et quitte.
///
/// Il existe parce que la capture d'écran système est refusée aux outils
/// qui n'ont pas la permission « Enregistrement de l'écran », et que les
/// previews Xcode ne voient pas les vraies données. Chaque écran est monté
/// dans une vraie `NSWindow` puis dessiné par `cacheDisplay` : contrairement
/// à `ImageRenderer`, cela rend aussi les `ScrollView`, les graphiques et
/// les cartes. Absent des builds Release.
@MainActor
enum SnapshotRunner {
    static let width: CGFloat = 1120
    static let height: CGFloat = 1500

    static var directory: URL? {
        ProcessInfo.processInfo.environment["HC_SNAPSHOT_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    /// Sections à capturer, séparées par des virgules dans `HC_SNAPSHOT_ONLY`
    /// (vide : toutes).
    static var only: Set<String> {
        Set((ProcessInfo.processInfo.environment["HC_SNAPSHOT_ONLY"] ?? "")
            .split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
    }

    static func runIfRequested(store: HealthStore, resolver: SourcePriorityResolver) {
        guard let directory else { return }
        Task { @MainActor in
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            await render(into: directory, store: store, resolver: resolver)
            NSApp.terminate(nil)
        }
    }

    private static func render(into directory: URL, store: HealthStore, resolver: SourcePriorityResolver) async {
        let dashboard = DashboardViewModel(store: store, resolver: resolver)
        let sleep = SleepViewModel(store: store, resolver: resolver)
        let activity = ActivityViewModel(store: store, resolver: resolver)
        let workouts = WorkoutsViewModel(store: store)
        let body = BodyViewModel(store: store, resolver: resolver)
        let training = TrainingViewModel(store: store)
        let correlations = CorrelationsViewModel(store: store, resolver: resolver)
        let trends = TrendsViewModel(store: store, resolver: resolver)
        try? dashboard.load()
        try? sleep.load()
        try? activity.load()
        try? workouts.load()
        try? body.load(period: .oneYear)
        try? training.load(readiness: dashboard.readiness)
        try? correlations.load()
        try? trends.load(period: .sixMonths)

        let screens: [(String, AnyView)] = [
            ("home", AnyView(DashboardView(viewModel: dashboard))),
            ("sleep", AnyView(SleepView(viewModel: sleep))),
            ("activity", AnyView(ActivityView(viewModel: activity))),
            ("workouts", AnyView(WorkoutsView(viewModel: workouts))),
            ("body", AnyView(BodyView(viewModel: body))),
            ("training", AnyView(TrainingView(viewModel: training))),
            ("correlations", AnyView(CorrelationsView(viewModel: correlations))),
            ("trends", AnyView(TrendsView(viewModel: trends)))
        ]
        let wanted = only

        // La fenêtre Réglages, à sa taille : jamais de synchro ni d'écoute
        // réseau ici, les modèles ne font que lire leur état.
        // Les onglets un à un : hors d'une scène `Settings`, un `TabView`
        // ne prend pas l'allure d'une barre d'outils de réglages.
        let sources = AnyView(SourcesSettingsTab(withingsViewModel: WithingsViewModel(store: store),
                                                 companionViewModel: CompanionViewModel(store: store)))
        let updates = AnyView(UpdatesSettingsTab(updater: nil))
        let sized: [(String, AnyView, CGSize)] = screens.map { ($0.0, $0.1, CGSize(width: width, height: height)) }
            + [("settings-sources", sources, CGSize(width: 760, height: 320)),
               ("settings-updates", updates, CGSize(width: 760, height: 160))]

        for (name, view, size) in sized where wanted.isEmpty || wanted.contains(name) {
            for (suffix, appearance) in [("light", NSAppearance.Name.aqua), ("dark", NSAppearance.Name.darkAqua)] {
                await capture(view, to: directory.appendingPathComponent("\(name)-\(suffix).png"),
                              appearance: appearance, size: size)
            }
        }
    }

    private static func capture(_ view: AnyView, to url: URL, appearance: NSAppearance.Name,
                                size: CGSize) async {
        let root = view
            .frame(width: size.width, height: size.height, alignment: .top)
            .background(Color(nsColor: .windowBackgroundColor))
            .environment(\.locale, HCFormat.locale)
            .environment(\.hcStaticRender, true)
        let hosting = NSHostingView(rootView: root)
        hosting.frame = NSRect(origin: .zero, size: size)

        let window = NSWindow(contentRect: hosting.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        window.makeKeyAndOrderFront(nil)

        // Deux tours de boucle : un pour la mise en page SwiftUI, un pour les
        // graphiques et la carte qui se dessinent après coup.
        try? await Task.sleep(for: .milliseconds(900))
        hosting.layoutSubtreeIfNeeded()
        window.displayIfNeeded()

        if let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) {
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
            if let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: url)
            }
        }
        window.close()
    }
}
#endif

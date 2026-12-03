import SwiftUI
import WidgetKit

/// Lit le résumé déposé par l'app. Jamais la base : l'extension n'a ni GRDB
/// ni la mémoire pour elle.
struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> HCWidgetEntry {
        HCWidgetEntry(date: .now, snapshot: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (HCWidgetEntry) -> Void) {
        completion(WidgetTimeline.entry(now: .now, snapshot: WidgetSnapshotStore.shared.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HCWidgetEntry>) -> Void) {
        let now = Date.now
        let entries = WidgetTimeline.entries(now: now, snapshot: WidgetSnapshotStore.shared.read(), calendar: .current)
        completion(Timeline(entries: entries,
                            policy: .after(WidgetTimeline.nextRefresh(after: now, calendar: .current))))
    }
}

private extension View {
    func widgetBackground() -> some View {
        containerBackground(HCColor.cardFill, for: .widget)
            .environment(\.locale, Locale(identifier: "fr_FR"))
    }
}

struct FormeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Forme", provider: SnapshotProvider()) { entry in
            FormeEntryView(entry: entry).widgetBackground()
        }
        .configurationDisplayName("Forme")
        .description("Votre score de forme du jour.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

/// Le petit widget sur l'écran d'accueil, la jauge sur l'écran verrouillé.
private struct FormeEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: HCWidgetEntry
    var body: some View {
        if family == .accessoryCircular {
            CircularFormeView(entry: entry)
        } else {
            FormeWidgetView(entry: entry)
        }
    }
}

struct NuitWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Nuit", provider: SnapshotProvider()) { entry in
            NuitWidgetView(entry: entry).widgetBackground()
        }
        .configurationDisplayName("Nuit")
        .description("Votre dernière nuit : durée, score et phases.")
        .supportedFamilies([.systemSmall])
    }
}

struct AujourdhuiWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Aujourdhui", provider: SnapshotProvider()) { entry in
            AujourdhuiWidgetView(entry: entry).widgetBackground()
        }
        .configurationDisplayName("Aujourd'hui")
        .description("Forme, nuit et poids, avec l'envoi au Mac.")
        .supportedFamilies([.systemMedium])
    }
}

struct FormeNuitWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FormeNuit", provider: SnapshotProvider()) { entry in
            RectangularFormeNuitView(entry: entry).widgetBackground()
        }
        .configurationDisplayName("Forme et nuit")
        .description("Le score de forme et la dernière nuit.")
        .supportedFamilies([.accessoryRectangular])
    }
}

@main
struct HealthCheckWidgetsBundle: WidgetBundle {
    var body: some Widget {
        FormeWidget()
        NuitWidget()
        AujourdhuiWidget()
        FormeNuitWidget()
    }
}

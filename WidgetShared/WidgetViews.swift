import SwiftUI
import WidgetKit

// Les widgets de l'iPhone. Compilés dans l'extension et dans l'app (pour les
// tests de rendu). Chaque chiffre porte son jour ; sans résumé, une phrase
// qui invite à ouvrir l'app, jamais un zéro.

private let calendar = Calendar.current

private struct WidgetPlaceholder: View {
    var body: some View {
        Text(WidgetText.placeholder)
            .font(.footnote)
            .foregroundStyle(HCColor.secondaryText)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct WidgetTitle: View {
    let title: String
    let systemImage: String
    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.semibold))
            .foregroundStyle(HCColor.brand)
    }
}

/// Barre des phases, proportions de la nuit.
private struct NightPhaseBar: View {
    let night: WidgetSnapshot.Night
    var body: some View {
        GeometryReader { proxy in
            let total = max(night.deepHours + night.remHours + night.coreHours, 0.001)
            HStack(spacing: 2) {
                ForEach(Array(phases.enumerated()), id: \.offset) { _, phase in
                    Capsule().fill(phase.color)
                        .frame(width: max(0, proxy.size.width - 4) * phase.hours / total)
                }
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }

    private var phases: [(hours: Double, color: Color)] {
        [(night.deepHours, HCColor.Sleep.deep), (night.remHours, HCColor.Sleep.rem), (night.coreHours, HCColor.Sleep.core)]
    }
}

/// Le score de forme et ce qu'on en dit, partagé par les widgets Forme et Aujourd'hui.
private struct ReadinessBlock: View {
    let snapshot: WidgetSnapshot
    let now: Date
    let numberSize: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let readiness = snapshot.readiness, readiness.isConclusive {
                Text("\(readiness.score)")
                    .font(.system(size: numberSize, weight: .bold, design: .rounded))
                    .foregroundStyle(WidgetText.readinessTone(readiness).color)
                    .contentTransition(.numericText())
                Text(readiness.label).font(.caption.weight(.medium)).lineLimit(2)
            } else {
                Text("—")
                    .font(.system(size: numberSize, weight: .bold, design: .rounded))
                    .foregroundStyle(HCColor.brand)
                Text("Pas assez de mesures").font(.caption.weight(.medium)).lineLimit(2)
            }
            Text(WidgetText.dayLabel(for: snapshot.generatedAt, now: now, calendar: calendar))
                .font(.caption2).foregroundStyle(HCColor.secondaryText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WidgetText.siriReadiness(snapshot, now: now, calendar: calendar))
    }
}

private struct NightBlock: View {
    let night: WidgetSnapshot.Night
    let now: Date
    let durationSize: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(SleepPhaseStyle.formatHours(night.asleepHours))
                .font(.system(size: durationSize, weight: .bold, design: .rounded))
            Text("score \(night.score)")
                .font(.caption.weight(.medium))
                .foregroundStyle(HCState(score: Double(night.score)).color)
            NightPhaseBar(night: night)
            Text(WidgetText.nightLabel(for: night.night, now: now, calendar: calendar))
                .font(.caption2).foregroundStyle(HCColor.secondaryText)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(WidgetText.nightLabel(for: night.night, now: now, calendar: calendar)
            + " : \(SleepPhaseStyle.formatHours(night.asleepHours)) de sommeil, score \(night.score) sur 100")
    }
}

// MARK: - Écran d'accueil

struct FormeWidgetView: View {
    let entry: HCWidgetEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetTitle(title: "Forme", systemImage: "heart.text.square")
            if let snapshot = entry.snapshot {
                ReadinessBlock(snapshot: snapshot, now: entry.date, numberSize: 44)
                Spacer(minLength: 0)
            } else {
                WidgetPlaceholder()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetTimeline.homeURL)
    }
}

struct NuitWidgetView: View {
    let entry: HCWidgetEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            WidgetTitle(title: "Nuit", systemImage: "moon.zzz.fill")
            if let snapshot = entry.snapshot {
                if let night = snapshot.night {
                    NightBlock(night: night, now: entry.date, durationSize: 30)
                } else {
                    Text("Aucune nuit enregistrée récemment.")
                        .font(.footnote).foregroundStyle(HCColor.secondaryText)
                }
                Spacer(minLength: 0)
            } else {
                WidgetPlaceholder()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(WidgetTimeline.sleepURL)
    }
}

struct AujourdhuiWidgetView: View {
    let entry: HCWidgetEntry
    var body: some View {
        if let snapshot = entry.snapshot {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 12) {
                    Link(destination: WidgetTimeline.homeURL) {
                        VStack(alignment: .leading, spacing: 4) {
                            WidgetTitle(title: "Forme", systemImage: "heart.text.square")
                            ReadinessBlock(snapshot: snapshot, now: entry.date, numberSize: 30)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(Color.primary)
                    }
                    Link(destination: WidgetTimeline.sleepURL) {
                        VStack(alignment: .leading, spacing: 4) {
                            WidgetTitle(title: "Nuit", systemImage: "moon.zzz.fill")
                            if let night = snapshot.night {
                                NightBlock(night: night, now: entry.date, durationSize: 22)
                            } else {
                                Text("Aucune nuit récente").font(.caption).foregroundStyle(HCColor.secondaryText)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .foregroundStyle(Color.primary)
                    }
                }
                Spacer(minLength: 0)
                if let weight = snapshot.weight {
                    Link(destination: WidgetTimeline.bodyURL) {
                        Text(WidgetText.weightLine(weight, now: entry.date, calendar: calendar)).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
                            .foregroundStyle(Color.primary)
                    }
                    .accessibilityLabel(WidgetText.siriWeight(snapshot, now: entry.date, calendar: calendar))
                }
                HStack {
                    Text(WidgetText.syncLabel(snapshot.lastSync, now: entry.date, calendar: calendar))
                        .font(.caption2).foregroundStyle(HCColor.secondaryText)
                    Spacer(minLength: 0)
                    WidgetSyncButtonSlot()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .widgetURL(WidgetTimeline.homeURL)
        } else {
            VStack(alignment: .leading, spacing: 6) {
                WidgetTitle(title: "Aujourd'hui", systemImage: "heart.text.square")
                WidgetPlaceholder()
            }
            .widgetURL(WidgetTimeline.homeURL)
        }
    }
}

/// « Synchroniser » : l'envoi au Mac, exécuté par l'app (`SyncNowIntent`).
struct WidgetSyncButtonSlot: View {
    var body: some View {
        Button(intent: SyncNowIntent()) {
            Label("Synchroniser", systemImage: "arrow.triangle.2.circlepath")
                .font(.caption2.weight(.semibold))
        }
        .tint(HCColor.brand)
    }
}

// MARK: - Écran verrouillé

struct CircularFormeView: View {
    let entry: HCWidgetEntry
    var body: some View {
        Group {
            if let score = WidgetText.gaugeScore(entry.snapshot, now: entry.date, calendar: calendar) {
                Gauge(value: Double(score), in: 0...100) {
                    Image(systemName: "heart")
                } currentValueLabel: {
                    Text("\(score)")
                }
                .gaugeStyle(.accessoryCircular)
                .accessibilityLabel(WidgetText.siriReadiness(entry.snapshot, now: entry.date, calendar: calendar))
            } else {
                Gauge(value: 0, in: 0...100) {
                    Image(systemName: "heart")
                } currentValueLabel: {
                    Text("—")
                }
                .gaugeStyle(.accessoryCircular)
                .accessibilityLabel(entry.snapshot == nil ? WidgetText.placeholder
                                    : WidgetText.siriReadiness(entry.snapshot, now: entry.date, calendar: calendar))
            }
        }
        .widgetURL(WidgetTimeline.homeURL)
    }
}

struct RectangularFormeNuitView: View {
    let entry: HCWidgetEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let snapshot = entry.snapshot {
                let readiness = WidgetText.gaugeScore(snapshot, now: entry.date, calendar: calendar).map { "\($0)" } ?? "—"
                Text("Forme \(readiness)").font(.headline)
                if let night = snapshot.night {
                    Text("Nuit \(SleepPhaseStyle.formatHours(night.asleepHours)) · \(night.score)")
                } else {
                    Text("Nuit —")
                }
                Text(WidgetText.dayLabel(for: snapshot.generatedAt, now: entry.date, calendar: calendar))
                    .font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("HealthCheck").font(.headline)
                Text("Ouvrez l'app").font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .widgetURL(WidgetTimeline.homeURL)
    }
}

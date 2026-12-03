import Foundation
import WidgetKit

struct HCWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot?
}

/// Quand les widgets se redessinent, et où ils mènent. L'app les recharge à
/// chaque nouveau résumé ; minuit fait passer « aujourd'hui » à « hier ».
enum WidgetTimeline {
    static func nextRefresh(after date: Date, calendar: Calendar) -> Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))!
    }

    /// Maintenant et minuit, même résumé : WidgetKit affiche la seconde entrée
    /// à l'heure dite (« aujourd'hui » devient « hier ») sans attendre un
    /// rechargement soumis à son budget.
    static func entries(now: Date, snapshot: WidgetSnapshot?, calendar: Calendar) -> [HCWidgetEntry] {
        [HCWidgetEntry(date: now, snapshot: snapshot),
         HCWidgetEntry(date: nextRefresh(after: now, calendar: calendar), snapshot: snapshot)]
    }

    static func entry(now: Date, snapshot: WidgetSnapshot?) -> HCWidgetEntry {
        HCWidgetEntry(date: now, snapshot: snapshot)
    }

    // Recopiés de `CompanionSection.deepLink`, que l'extension ne compile pas ;
    // `WidgetTimelineTests` vérifie qu'ils concordent.
    static let homeURL = URL(string: "healthcheck://section/home")!
    static let sleepURL = URL(string: "healthcheck://section/sleep")!
    static let bodyURL = URL(string: "healthcheck://section/body")!
}

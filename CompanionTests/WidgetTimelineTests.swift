import XCTest
@testable import HealthCheckCompanion

/// Quand les widgets se redessinent, et où ils mènent.
final class WidgetTimelineTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }()

    private func date(_ d: Int, _ h: Int, _ m: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: h, minute: m))!
    }

    /// À minuit, « aujourd'hui » devient « hier » : le widget doit se redessiner.
    func test_nextRefresh_isNextMidnight() {
        XCTAssertEqual(WidgetTimeline.nextRefresh(after: date(2, 23, 50), calendar: calendar), date(3, 0))
        XCTAssertEqual(WidgetTimeline.nextRefresh(after: date(3, 0), calendar: calendar), date(4, 0))
    }

    func test_entry_withoutSnapshot_isEmpty() {
        let entry = WidgetTimeline.entry(now: date(3, 8), snapshot: nil)
        XCTAssertNil(entry.snapshot)
        XCTAssertEqual(entry.date, date(3, 8))
    }

    /// L'extension ne compile pas `CompanionSection` : ses liens sont recopiés.
    func test_widgetURLs_matchTheAppDeepLinks() {
        XCTAssertEqual(WidgetTimeline.homeURL, CompanionSection.deepLink(.home))
        XCTAssertEqual(WidgetTimeline.sleepURL, CompanionSection.deepLink(.sleep))
        XCTAssertEqual(WidgetTimeline.bodyURL, CompanionSection.deepLink(.body))
    }

    /// Une heure fixe, juste entre deux rechargements (« il y a 2 h » restait
    /// figé jusqu'au rechargement suivant).
    func test_syncLabel_isAnAbsoluteTime() {
        let now = date(3, 10)
        XCTAssertEqual(WidgetText.syncLabel(nil, now: now, calendar: calendar), "Jamais synchronisé")
        XCTAssertEqual(WidgetText.syncLabel(date(3, 8, 5), now: now, calendar: calendar), "Synchro à 08:05")
        XCTAssertEqual(WidgetText.syncLabel(date(2, 21, 30), now: now, calendar: calendar), "Synchro hier à 21:30")
        XCTAssertEqual(WidgetText.syncLabel(date(1, 10), now: now, calendar: calendar), "Synchro le mar. 1 déc.")
    }

    /// Deux entrées : maintenant et minuit. WidgetKit affiche la seconde à
    /// l'heure dite, sans attendre un rechargement soumis à son budget.
    func test_entries_includeTheNextMidnight() {
        let entries = WidgetTimeline.entries(now: date(2, 23, 50), snapshot: nil, calendar: calendar)
        XCTAssertEqual(entries.map(\.date), [date(2, 23, 50), date(3, 0)])
    }
}

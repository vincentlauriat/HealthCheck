import XCTest
@testable import HealthCheckCompanion

/// Rotation ou pli : l'écran est reconstruit et revient au bloc gardé en
/// scène, traduit dans la nouvelle mise en page.
final class CompanionScrollMemoryTests: XCTestCase {
    func test_homeBlock_narrowRestoresEveryBlockToItself() {
        for block in HomeBlock.allCases {
            XCTAssertEqual(HomeBlock.restored(from: block.rawValue, wide: false), block)
        }
    }

    /// L'Accueil large n'a pas de bloc « Aujourd'hui » à lui seul : il vit
    /// dans la rangée de la forme du jour. Sans cette traduction, tourner le
    /// téléphone sur « Aujourd'hui » ramènerait en haut de l'écran.
    func test_homeBlock_todayResolvesToTheReadinessRowWhenWide() {
        XCTAssertEqual(HomeBlock.restored(from: HomeBlock.today.rawValue, wide: true), .readiness)
        for block in HomeBlock.allCases where block != .today {
            XCTAssertEqual(HomeBlock.restored(from: block.rawValue, wide: true), block)
        }
    }

    func test_restored_nothingStoredOrUnknownValueGivesNil() {
        XCTAssertNil(HomeBlock.restored(from: nil, wide: false))
        XCTAssertNil(HomeBlock.restored(from: "bloc-disparu", wide: true))
    }

    func test_scrollKeys_areDistinctPerSection() {
        let keys = Set(CompanionSection.allCases.map(CompanionSceneStorage.scroll))
        XCTAssertEqual(keys.count, CompanionSection.allCases.count)
        XCTAssertFalse(keys.contains(CompanionSceneStorage.section))
    }

    /// Avant la restauration, le premier rendu ne doit rien écraser.
    func test_valueToStore_keepsStoredValueBeforeRestore() {
        XCTAssertEqual(HomeBlock.valueToStore(after: .header, restored: false, stored: "insights"), "insights")
    }

    func test_valueToStore_savesTheNewTopBlockOnceRestored() {
        XCTAssertEqual(HomeBlock.valueToStore(after: .week, restored: true, stored: "insights"), "week")
    }

    /// Le système remet parfois la position à `nil` (contenu reconstruit,
    /// bloc disparu) : ce n'est pas un défilement de l'utilisateur, la valeur
    /// gardée doit survivre.
    func test_valueToStore_nilPositionNeverErasesTheSavedAnchor() {
        XCTAssertEqual(HomeBlock.valueToStore(after: nil, restored: true, stored: "insights"), "insights")
    }

    // MARK: - Activité

    func test_activityBlock_narrowRestoresEveryBlockToItself() {
        for block in ActivityBlock.allCases {
            XCTAssertEqual(ActivityBlock.restored(from: block.rawValue, wide: false), block)
        }
    }

    /// L'Activité large pose les quatorze jours à côté de l'effort du jour :
    /// pas de bloc « quatorze jours » à lui seul.
    func test_activityBlock_historyResolvesToTheTodayRowWhenWide() {
        XCTAssertEqual(ActivityBlock.restored(from: ActivityBlock.history.rawValue, wide: true), .today)
        for block in ActivityBlock.allCases where block != .history {
            XCTAssertEqual(ActivityBlock.restored(from: block.rawValue, wide: true), block)
        }
    }

    // MARK: - Sommeil

    func test_sleepBlock_narrowRestoresEveryBlockToItself() {
        for block in SleepBlock.allCases {
            XCTAssertEqual(SleepBlock.restored(from: block.rawValue, wide: false), block)
        }
    }

    /// Le Sommeil large pose les moyennes à côté de la dernière nuit.
    func test_sleepBlock_averagesResolveToTheLastNightRowWhenWide() {
        XCTAssertEqual(SleepBlock.restored(from: SleepBlock.averages.rawValue, wide: true), .lastNight)
        for block in SleepBlock.allCases where block != .averages {
            XCTAssertEqual(SleepBlock.restored(from: block.rawValue, wide: true), block)
        }
    }

    // MARK: - Entraînement

    func test_trainingBlock_narrowRestoresEveryBlockToItself() {
        for block in TrainingBlock.allCases {
            XCTAssertEqual(TrainingBlock.restored(from: block.rawValue, wide: false), block)
        }
    }

    /// L'Entraînement large pose la charge et le VO₂max à côté des séances de
    /// la semaine : pas de bloc « charge » à lui seul.
    func test_trainingBlock_loadResolvesToTheWeekRowWhenWide() {
        XCTAssertEqual(TrainingBlock.restored(from: TrainingBlock.load.rawValue, wide: true), .week)
        for block in TrainingBlock.allCases where block != .load {
            XCTAssertEqual(TrainingBlock.restored(from: block.rawValue, wide: true), block)
        }
    }

    // MARK: - Séances

    /// Séances ne garde son défilement que sur l'écran étroit, où chaque
    /// bloc existe tel quel.
    func test_workoutsBlock_restoresEveryBlockToItself() {
        for block in WorkoutsBlock.allCases {
            XCTAssertEqual(WorkoutsBlock.restored(from: block.rawValue, wide: false), block)
        }
    }
}

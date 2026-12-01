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

    // MARK: - Tendances

    func test_trendsBlock_narrowRestoresEveryBlockToItself() {
        for block in TrendsBlock.allCases {
            XCTAssertEqual(TrendsBlock.restored(from: block.rawValue, wide: false), block)
        }
    }

    /// Les Tendances larges vont par deux : poids à côté de la FC repos,
    /// sommeil à côté de la VO₂ max.
    func test_trendsBlock_rightHandCardsResolveToTheirRowWhenWide() {
        XCTAssertEqual(TrendsBlock.restored(from: TrendsBlock.weight.rawValue, wide: true), .restingHeartRate)
        XCTAssertEqual(TrendsBlock.restored(from: TrendsBlock.sleep.rawValue, wide: true), .vo2Max)
        for block in [TrendsBlock.header, .restingHeartRate, .vo2Max] {
            XCTAssertEqual(TrendsBlock.restored(from: block.rawValue, wide: true), block)
        }
    }

    // MARK: - Corrélations

    func test_correlationsBlock_narrowRestoresEveryCardToItself() {
        XCTAssertEqual(CorrelationsBlock.restored(from: "header", wide: false), .header)
        for index in 0..<5 {
            XCTAssertEqual(CorrelationsBlock.restored(from: "card-\(index)", wide: false), .card(index))
        }
    }

    /// Deux questions par rangée en large : la question de droite se
    /// retrouve par celle de gauche.
    func test_correlationsBlock_oddCardsResolveToTheirRowWhenWide() {
        XCTAssertEqual(CorrelationsBlock.restored(from: "card-1", wide: true), .card(0))
        XCTAssertEqual(CorrelationsBlock.restored(from: "card-3", wide: true), .card(2))
        XCTAssertEqual(CorrelationsBlock.restored(from: "card-4", wide: true), .card(4))
        XCTAssertEqual(CorrelationsBlock.restored(from: "header", wide: true), .header)
    }

    func test_correlationsBlock_unknownValueGivesNil() {
        XCTAssertNil(CorrelationsBlock.restored(from: "card-", wide: false))
        XCTAssertNil(CorrelationsBlock.restored(from: "card--1", wide: false))
        XCTAssertNil(CorrelationsBlock.restored(from: "insights", wide: true))
        // Une seule écriture par rang : « card-01 » n'est pas « card-1 ».
        XCTAssertNil(CorrelationsBlock.restored(from: "card-01", wide: false))
        XCTAssertNil(CorrelationsBlock.restored(from: "card-+1", wide: false))
    }

    // MARK: - Corps

    func test_bodyBlock_narrowRestoresEveryBlockToItself() {
        for block in BodyBlock.allCases {
            XCTAssertEqual(BodyBlock.restored(from: block.rawValue, wide: false), block)
        }
    }

    /// Le Corps large pose la composition à côté de la carte héros.
    func test_bodyBlock_compositionResolvesToTheHeroRowWhenWide() {
        XCTAssertEqual(BodyBlock.restored(from: BodyBlock.composition.rawValue, wide: true), .hero)
        for block in BodyBlock.allCases where block != .composition {
            XCTAssertEqual(BodyBlock.restored(from: block.rawValue, wide: true), block)
        }
    }
}

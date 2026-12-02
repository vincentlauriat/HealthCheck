import HealthKit
import XCTest
@testable import HealthCheckCompanion

final class CompanionOnboardingTests: XCTestCase {
    func test_firstLaunch_showsTheOnboarding() {
        XCTAssertTrue(CompanionOnboarding.shouldShow(completed: false, requestStatus: .shouldRequest, fixture: .none))
    }

    func test_onceContinued_neverShowsItAgain() {
        XCTAssertFalse(CompanionOnboarding.shouldShow(completed: true, requestStatus: .shouldRequest, fixture: .none))
    }

    /// Mise à jour depuis une version sans écran d'accueil : la demande
    /// système a déjà eu sa réponse, l'écran n'a plus rien à annoncer.
    func test_userWhoAlreadyAnsweredTheSystemPrompt_doesNotSeeIt() {
        XCTAssertFalse(CompanionOnboarding.shouldShow(completed: false, requestStatus: .unnecessary, fixture: .none))
    }

    func test_unknownStatus_showsIt() {
        XCTAssertTrue(CompanionOnboarding.shouldShow(completed: false, requestStatus: .unknown, fixture: .none))
    }

    func test_fixtureDatabase_skipsIt_andForceHookShowsIt() {
        XCTAssertFalse(CompanionOnboarding.shouldShow(completed: false, requestStatus: .shouldRequest, fixture: .skip))
        XCTAssertTrue(CompanionOnboarding.shouldShow(completed: true, requestStatus: .unnecessary, fixture: .force))
    }

    /// Réveil en arrière-plan par la livraison HealthKit avec un état
    /// inconnu : ne pas attendre un écran que personne ne verra, sinon ni
    /// ingestion ni synchro pour toute la vie du processus.
    func test_backgroundLaunch_neverWaitsOnTheOnboarding() {
        XCTAssertFalse(CompanionOnboarding.shouldShow(completed: false, requestStatus: .unknown,
                                                      fixture: .none, isForeground: false))
        XCTAssertFalse(CompanionOnboarding.shouldShow(completed: false, requestStatus: .shouldRequest,
                                                      fixture: .none, isForeground: false))
    }

    func test_alreadyAnsweredPrompt_isRememberedOnce() {
        XCTAssertTrue(CompanionOnboarding.shouldMarkCompleted(completed: false, requestStatus: .unnecessary, fixture: .none))
        XCTAssertFalse(CompanionOnboarding.shouldMarkCompleted(completed: false, requestStatus: .unknown, fixture: .none))
        XCTAssertFalse(CompanionOnboarding.shouldMarkCompleted(completed: false, requestStatus: .shouldRequest, fixture: .none))
        XCTAssertFalse(CompanionOnboarding.shouldMarkCompleted(completed: true, requestStatus: .unnecessary, fixture: .none))
        XCTAssertFalse(CompanionOnboarding.shouldMarkCompleted(completed: false, requestStatus: .unnecessary, fixture: .skip))
    }

    func test_fixture_readsTheEnvironment() {
        XCTAssertEqual(CompanionOnboarding.Fixture(environment: [:]), .none)
        XCTAssertEqual(CompanionOnboarding.Fixture(environment: ["HC_FIXTURE_DB": "/x"]), .skip)
        XCTAssertEqual(CompanionOnboarding.Fixture(environment: ["HC_FIXTURE_DB": "/x", "HC_FIXTURE_ONBOARDING": "1"]),
                       .force)
    }
}

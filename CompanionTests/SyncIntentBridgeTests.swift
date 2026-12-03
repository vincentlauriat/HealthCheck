import XCTest
import AppIntents
@testable import HealthCheckCompanion

/// Le bouton « Synchroniser » du widget : il passe par l'app, jamais par l'extension.
@MainActor
final class SyncIntentBridgeTests: XCTestCase {
    override func tearDown() {
        SyncIntentBridge.handler = nil
    }

    func test_run_callsTheHandlerOnce() async {
        var calls = 0
        SyncIntentBridge.handler = { calls += 1; return true }
        try? await SyncIntentBridge.run()
        XCTAssertEqual(calls, 1)
    }

    /// Hors de l'app (handler absent) : une erreur que Siri lit, jamais un faux succès.
    func test_run_withoutHandler_throwsUnavailable() async {
        SyncIntentBridge.handler = nil
        do {
            try await SyncIntentBridge.run()
            XCTFail("un succès sans synchro")
        } catch let error as SyncIntentError {
            XCTAssertEqual(error, .unavailable)
        } catch { XCTFail("\(error)") }
    }

    /// Synchro ratée ou déjà en cours : une erreur, pas un succès.
    func test_run_failedSync_throwsFailed() async {
        SyncIntentBridge.handler = { false }
        do {
            try await SyncIntentBridge.run()
            XCTFail("un succès sans synchro")
        } catch let error as SyncIntentError {
            XCTAssertEqual(error, .failed)
        } catch { XCTFail("\(error)") }
    }

    /// C'est cette conformité qui fait tourner l'action dans le processus de
    /// l'app (là où vit la synchro) plutôt que dans l'extension du widget.
    func test_syncNowIntent_isALiveActivityIntent() {
        XCTAssertTrue((SyncNowIntent() as Any) is any LiveActivityIntent)
    }

    /// Siri répond sans ouvrir l'app.
    func test_questions_doNotOpenTheApp() {
        XCTAssertFalse(ReadinessQuestionIntent.openAppWhenRun)
        XCTAssertFalse(NightQuestionIntent.openAppWhenRun)
        XCTAssertFalse(WeightQuestionIntent.openAppWhenRun)
    }
}

# iPhone widgets and Siri Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Home and Lock Screen widgets (Forme, Nuit, Aujourd'hui), a « Synchroniser » widget button and three Siri questions, all fed by a small JSON snapshot that the iPhone app writes into an App Group.

**Architecture:** A new `WidgetShared/` folder is compiled into both the app and a new `HealthCheckWidgets` extension. It holds `WidgetSnapshot` (Codable), `WidgetSnapshotStore` (read/write JSON), `WidgetText` (every sentence and date label) and the widget views. The app builds the snapshot from the existing `CompanionHomeSnapshot` and writes it from `CompanionAdvisorViewModel` and after a sync. The extension and the Siri intents only read it.

**Tech Stack:** SwiftUI, WidgetKit, AppIntents (iOS 17), XCTest; XcodeGen project.

**Spec:** `docs/superpowers/specs/2026-12-02-iphone-widgets-siri-design.md`

## Global Constraints

- iPhone only (`TARGETED_DEVICE_FAMILY "1"`), iOS 17. No Mac widgets, iPad or Watch in this PR.
- App Group `group.fr.vincentlauriat.healthcheck`; extension `HealthCheckWidgets`, bundle id `fr.vincentlauriat.healthcheck.companion.widgets`.
- No HealthKit writes, no new permission. The extension never opens the SQLite store and never links GRDB.
- A widget never shows a number older than it says: a stale value carries « hier » or its date, never « aujourd'hui ».
- French UI with full accents, vouvoiement. The weight sentence is `BodyHeadline.text`, unchanged.
- Colours come from existing tokens only: `HCState(score:).color`, `HCColor.brand` (inconclusive score), `HCColor.Sleep.*`. Widget backgrounds use `containerBackground`.
- Deep links: `healthcheck://section/<home|sleep|body>`.
- Tests: iOS `xcodebuild test -scheme HealthCheckCompanion -destination 'platform=iOS Simulator,name=HC iPhone 18 Pro' -collect-test-diagnostics never` (no `CODE_SIGNING_ALLOWED=NO`). Run `xcodegen generate` after touching `project.yml` or adding files. Each regression test must be seen failing by mutation.
- Engines take `today`/`now` and `calendar` as parameters. Never call `Date()` in a test.

## Review Focus

- No snapshot yet (fresh install, app never opened): widgets and Siri say « Ouvrez HealthCheck… », never 0/100 → `test_placeholderText_whenNoSnapshot` (Task 1), `test_entry_withoutSnapshot_isEmpty` (Task 4).
- A snapshot written by an older or future app version, or a corrupt file: decoding fails silently and counts as no snapshot, with no crash → `test_store_corruptFile_readsAsNil` (Task 1).
- Store unavailable (`storeUnavailable`): the last good snapshot must not be overwritten by an empty one → `test_refreshFailure_keepsPreviousWidgetSnapshot` (Task 2).
- Inconclusive readiness (too little measured): no state colour and no verdict, same as `HomeReadinessCard` → `test_readinessTone_inconclusiveIsNeutral` (Task 1).
- Midnight rollover: a score computed yesterday reads « hier » after midnight, and the timeline reloads at the next midnight → `test_dayLabel_rollsOverAtMidnight` (Task 1), `test_nextRefresh_isNextMidnight` (Task 4).

---

### Task 1: Snapshot model, store and texts

**Files:**
- Create: `WidgetShared/WidgetSnapshot.swift`, `WidgetShared/WidgetSnapshotStore.swift`, `WidgetShared/WidgetText.swift`
- Modify: `project.yml` (add `WidgetShared` to the `HealthCheckCompanion` sources)
- Test: `CompanionTests/WidgetSnapshotTests.swift`

**Interfaces:**
- Produces:
  - `struct WidgetSnapshot: Codable, Equatable { static let currentVersion = 1; let version: Int; let generatedAt: Date; let readiness: Readiness?; let night: Night?; let weight: Weight?; var lastSync: Date? }`
    - `struct Readiness: Codable, Equatable { let score: Int; let label: String; let isConclusive: Bool }`
    - `struct Night: Codable, Equatable { let night: Date; let asleepHours: Double; let deepHours: Double; let remHours: Double; let coreHours: Double; let score: Int }`
    - `struct Weight: Codable, Equatable { let day: Date; let kg: Double; let headline: String }`
  - `struct WidgetSnapshotStore { static let appGroup = "group.fr.vincentlauriat.healthcheck"; init(directory: URL?); static var shared: WidgetSnapshotStore; func read() -> WidgetSnapshot?; func write(_: WidgetSnapshot) throws }`. File `widget-snapshot.json`. `shared` uses `FileManager.containerURL(forSecurityApplicationGroupIdentifier:)`; a nil directory reads nil and writes nothing.
  - `enum WidgetText`:
    - `dayLabel(for: Date, now: Date, calendar: Calendar) -> String`
    - `readinessTone(_: WidgetSnapshot.Readiness) -> HCState`, returning `.neutral` when inconclusive
    - `siriReadiness(_: WidgetSnapshot?, now:, calendar:) -> String`, `siriNight(…) -> String`, `siriWeight(…) -> String`
    - `static let placeholder = "Ouvrez HealthCheck une première fois pour voir vos chiffres ici."`

- [ ] **Step 1: Write the failing tests** in `CompanionTests/WidgetSnapshotTests.swift`. Use a fixed `Calendar(identifier: .gregorian)` in Europe/Paris and fixed dates.
  - `test_store_roundTrip`: write to a temporary directory, then `read() == written`.
  - `test_store_missingFile_readsAsNil`.
  - `test_store_corruptFile_readsAsNil`: write `Data("{".utf8)` to the file.
  - `test_store_otherVersion_readsAsNil`: `version: 99`.
  - `test_store_nilDirectory_readsNilAndWriteDoesNotThrow`.
  - `test_dayLabel_sameDayIsToday`: expect `"aujourd'hui"`.
  - `test_dayLabel_rollsOverAtMidnight`: generated at 23:50, now 00:05 the next day, expect `"hier"`.
  - `test_dayLabel_olderShowsTheDate`: 3 days earlier, expect `"lun. 30 nov."`. Use the format `.dateTime.weekday(.abbreviated).day().month(.abbreviated)`, locale `fr_FR`.
  - `test_readinessTone_inconclusiveIsNeutral`: score 90 and `isConclusive: false` give `.neutral`; score 90 and conclusive give `.good`.
  - `test_placeholderText_whenNoSnapshot`: all three Siri sentences equal `WidgetText.placeholder` for a nil snapshot.
  - `test_siriReadiness_todayAndYesterday`: today, the sentence contains `"78 sur 100"` and the label and does not contain `"hier"`; yesterday, it starts with `"Hier"`.
  - `test_siriNight_usesTheAppDurationFormat`: the sentence contains `SleepPhaseStyle.formatHours(7.2)` and `"score 82 sur 100"`.
  - `test_siriWeight_isTheHeadline`: the sentence contains `weight.headline`.

- [ ] **Step 2: Run them.** Run `xcodegen generate`, then the iOS test command with `-only-testing:HealthCheckCompanionTests/WidgetSnapshotTests`. Expected: compile failure, because `WidgetSnapshot` is not defined.

- [ ] **Step 3: Implement the three files.**
  - JSON uses `.iso8601` dates; `write` is atomic.
  - `read` returns nil when `version != currentVersion`.
  - Siri sentences are one short line in the vouvoiement:
    - readiness: « Votre forme du jour : 78 sur 100, <label>. » Yesterday: « Hier, votre forme était de 78 sur 100, <label>. » Older: « Le <date>, … »;
    - an inconclusive score: « Pas assez de mesures pour un score de forme aujourd'hui. »
  - Date labels never say « aujourd'hui » for a past day.

- [ ] **Step 4: Run them.** Expected: PASS. Then mutate `dayLabel` to compare only the hour, and watch `test_dayLabel_rollsOverAtMidnight` fail. Restore it.

- [ ] **Step 5: Commit** `feat(widgets): snapshot model, store and texts`.

### Task 2: The app writes the snapshot

**Files:**
- Create: `Companion/WidgetSnapshotBuilder.swift`
- Modify: `Companion/Companion.entitlements` (App Group), `Companion/CompanionAdvisorViewModel.swift` (`CompanionHomeSnapshot`, `defaultCompute`, `refresh`, `apply`), `Companion/CompanionViewModel.swift:170-190` (`syncNow`), `Companion/CompanionApp.swift`, `project.yml`
- Test: `CompanionTests/CompanionAdvisorViewModelTests.swift`, `CompanionTests/WidgetSnapshotBuilderTests.swift`

**Interfaces:**
- Consumes: `WidgetSnapshot`, `WidgetSnapshotStore` (Task 1).
- Produces:
  - `CompanionHomeSnapshot` gains `lastNight: NightSummary?`, `latestWeight: TrendPoint?`, `weightTrend: WeightTrend?` and `weightDelta30d: Double?`.
  - `enum WidgetSnapshotBuilder { static func make(from: CompanionHomeSnapshot, generatedAt: Date, lastSync: Date?) -> WidgetSnapshot }`.
  - `CompanionAdvisorViewModel.init(…, publishWidget: @escaping (WidgetSnapshot) -> Void = CompanionAdvisorViewModel.defaultPublishWidget)`. The default writes to `WidgetSnapshotStore.shared`, then calls `WidgetCenter.shared.reloadAllTimelines()`.
  - `CompanionViewModel.syncNow()` updates `lastSync` in the stored snapshot (read, set, write, reload) after a successful sync.

- [ ] **Step 1: Write the failing tests.**
  - `WidgetSnapshotBuilderTests`:
    - `test_make_copiesReadinessNightAndWeight`: score rounded to `Int`, `isConclusive` carried, night score rounded, `weight.headline == BodyHeadline.text(weightKg:trend:delta30dKg:)` with the same inputs.
    - `test_make_withoutWeighing_hasNoWeight`.
    - `test_make_withoutReadiness_hasNoReadiness`.
  - `CompanionAdvisorViewModelTests`:
    - `test_refresh_publishesWidgetSnapshot`: an injected `compute` and an injected `publishWidget` that records its argument; after `refresh()`, one snapshot is recorded with `generatedAt == now()`.
    - `test_refreshFailure_keepsPreviousWidgetSnapshot`: `compute` throws, so nothing is published.

- [ ] **Step 2: Run them.** Expected: compile failure (`WidgetSnapshotBuilder` and the `publishWidget` parameter are not defined).

- [ ] **Step 3: Implement.**
  - In `defaultCompute`:
    - `lastNight` is `SleepScoreEngine.summarize(resolver.resolve(store.sleepRecords(from: today − 2 days, to: today)), calendar:).last`;
    - weight comes from the existing 30-day `weightDaily`: `latestWeight = weightDaily.last`, `weightTrend = WeightEngine.trend(…)` (already computed for the alert; reuse it), `weightDelta30d` as today.
  - `apply` calls `publishWidget(WidgetSnapshotBuilder.make(…))`, and `lastSync` comes from `WidgetSnapshotStore.shared.read()?.lastSync`. To keep this testable, the view model is given `lastSync: () -> Date?` with that default.
  - The failure branch publishes nothing.
  - Add the `com.apple.security.application-groups` entitlement with the group to `Companion/Companion.entitlements`.

- [ ] **Step 4: Run the whole iOS suite.** Expected: all pass. Mutation: publish from the failure branch, and watch `test_refreshFailure_keepsPreviousWidgetSnapshot` fail. Restore it.

- [ ] **Step 5: Commit** `feat(widgets): app writes the widget snapshot`.

### Task 3: Deep links

**Files:**
- Modify: `Companion/CompanionRootView.swift` (add `.onOpenURL`), `project.yml` (`CFBundleURLTypes` with scheme `healthcheck` in the Companion Info properties)
- Test: `CompanionTests/CompanionSectionTests.swift`

**Interfaces:**
- Produces: `CompanionSection.init?(deepLink: URL)` and `static func deepLink(_: CompanionSection) -> URL`, for `healthcheck://section/<rawValue>`.

- [ ] **Step 1: Write the failing tests.**
  - `test_deepLink_roundTripsEverySection`: for every case, `CompanionSection(deepLink: .deepLink(s)) == s`.
  - `test_deepLink_rejectsOtherSchemesAndUnknownSections`: `https://section/sleep`, `healthcheck://section/nope` and `healthcheck://other/sleep` all give nil.

- [ ] **Step 2: Run them.** Expected: compile failure.

- [ ] **Step 3: Implement.** `.onOpenURL` sets `sectionRawValue` and, on a narrow screen, resets the home and training paths in the same way a tab selection does.

- [ ] **Step 4: Run them.** Expected: PASS. Mutation: accept any scheme, and watch the reject test fail. Restore it. Then a manual check on the simulator: run `xcrun simctl openurl <id> healthcheck://section/body` with the fixture app running, take a screenshot and look at it.

- [ ] **Step 5: Commit** `feat(companion): healthcheck:// section deep links`.

### Task 4: Widget extension

**Files:**
- Create:
  - `Widgets/HealthCheckWidgetsBundle.swift` (`@main WidgetBundle`);
  - `Widgets/Info.plist` and `Widgets/Widgets.entitlements` (App Group);
  - `WidgetShared/WidgetViews.swift` (`FormeWidgetView`, `NuitWidgetView`, `AujourdhuiWidgetView`, `CircularFormeView`, `RectangularFormeNuitView`);
  - `WidgetShared/WidgetTimeline.swift`.
- Modify: `project.yml`:
  - new target `HealthCheckWidgets`, type `app-extension`, iOS 17, `DEVELOPMENT_TEAM KFLACS69T9`, automatic signing;
  - sources: `Widgets`, `WidgetShared`, `HealthCheckShared/Design/Theme.swift`, `HealthCheckShared/Design/SleepPhaseStyle.swift`, `HealthCheckShared/Analysis/TrainingLoadMonitor.swift`, plus only what the compiler then asks for. **Stop and ledger if the chain reaches `Persistence/` or GRDB.**
  - Embed the target in `HealthCheckCompanion`.
- Test: `CompanionTests/WidgetTimelineTests.swift`, `CompanionTests/WidgetRenderTests.swift`

**Interfaces:**
- Consumes: `WidgetSnapshot`, `WidgetSnapshotStore`, `WidgetText` (Task 1); `CompanionSection.deepLink` (Task 3). That file is not in the extension, so copy the three URLs as constants in `WidgetTimeline`, and add a test that the two agree.
- Produces:
  - `struct HCWidgetEntry: TimelineEntry { let date: Date; let snapshot: WidgetSnapshot? }`;
  - `enum WidgetTimeline { static func nextRefresh(after: Date, calendar: Calendar) -> Date; static func entry(now: Date, snapshot: WidgetSnapshot?) -> HCWidgetEntry; static let homeURL, sleepURL, bodyURL: URL }`.
  - Widget kinds: `"Forme"` (`.systemSmall`, `.accessoryCircular`), `"Nuit"` (`.systemSmall`), `"Aujourdhui"` (`.systemMedium`), `"FormeNuit"` (`.accessoryRectangular`). Each has `widgetURL` set to its section, and the medium widget links its rows to their sections.

- [ ] **Step 1: Write the failing tests.**
  - `test_nextRefresh_isNextMidnight`: 23:50 gives 00:00 the next day; 00:00 exactly gives the following midnight.
  - `test_entry_withoutSnapshot_isEmpty`: `snapshot == nil`, so the view shows `WidgetText.placeholder`.
  - `test_widgetURLs_matchTheAppDeepLinks`.
  - `WidgetRenderTests.test_render_allFamilies_lightAndDark`:
    - render each view with `ImageRenderer` for a full snapshot, an empty snapshot and an inconclusive score;
    - assert that a non-nil image comes out at the family size;
    - write PNGs to `NSTemporaryDirectory()/widgets/` for a visual check.

- [ ] **Step 2: Run them.** Expected: compile failure.

- [ ] **Step 3: Implement.**
  - The provider reads `WidgetSnapshotStore.shared` and returns a timeline with policy `.after(WidgetTimeline.nextRefresh(…))`.
  - Views:
    - the score number is in `HCState` colour, or `HCColor.brand` and « — » when inconclusive;
    - the night bar uses `HCColor.Sleep` proportions;
    - every value carries `WidgetText.dayLabel`;
    - the medium widget shows the last sync (« Synchro il y a 2 h », or « Jamais synchronisé ») and leaves room for the button from Task 5;
    - accessibility labels read the number with its unit and its day.

- [ ] **Step 4: Run and look.**
  - Run the tests: expected PASS.
  - Mutation: drop `+1 day` in `nextRefresh`, and watch the test fail. Restore it.
  - Open the rendered PNGs (light, dark, placeholder, inconclusive) and look at them.
  - Build the app with the embedded extension: `xcodebuild build -scheme HealthCheckCompanion -destination 'generic/platform=iOS Simulator'`.

- [ ] **Step 5: Commit** `feat(widgets): Home and Lock Screen widgets`.

### Task 5: Sync button and Siri shortcuts

**Files:**
- Create: `WidgetShared/SyncNowIntent.swift` (in both targets), `Companion/Intents/HealthCheckShortcuts.swift` (`AppShortcutsProvider`, app only), `Companion/Intents/AskIntents.swift` (app only)
- Modify:
  - `Companion/CompanionApp.swift`: build `CompanionViewModel` as a local in `init()`, give it to `StateObject(wrappedValue:)`, and set `SyncNowIntent.perform` to call it through `SyncIntentBridge.run` (see Interfaces);
  - `WidgetShared/WidgetViews.swift`: add `Button(intent: SyncNowIntent())` labelled « Synchroniser » to the medium widget;
  - `project.yml`: Companion Info gains `INAlternativeAppNames` with the name `HealthCheck`, so that « dans HealthCheck » matches.
- Test: `CompanionTests/SyncIntentBridgeTests.swift`

**Interfaces:**
- Consumes: `WidgetSnapshotStore`, `WidgetText.siri*` (Task 1); `CompanionViewModel.syncNow()`.
- Produces:
  - `struct SyncNowIntent: AppIntent, LiveActivityIntent`, title « Synchroniser avec le Mac ». Its `perform()` calls `await SyncIntentBridge.run()` and returns `.result()`.
  - `@MainActor enum SyncIntentBridge { static var handler: (() async -> Void)?; static func run() async }`. With no handler, `run` does nothing. The extension never sets the handler, and the intent runs in the app's process because it is a `LiveActivityIntent`.
  - The intents `ReadinessQuestionIntent`, `NightQuestionIntent` and `WeightQuestionIntent` return `.result(dialog: IntentDialog(stringLiteral: WidgetText.siri…(WidgetSnapshotStore.shared.read(), now: .now, calendar: .current)))`. `openAppWhenRun` is false.
  - The phrases, each with `\(.applicationName)`:
    - « Quel est mon score de forme dans \(.applicationName) »;
    - « Comment était ma nuit dans \(.applicationName) »;
    - « Où en est mon poids dans \(.applicationName) ».

- [ ] **Step 1: Write the failing tests.**
  - `test_run_callsTheHandlerOnce`.
  - `test_run_withoutHandler_doesNothing`.
  - `test_syncNowIntent_isALiveActivityIntent`: `XCTAssertTrue((SyncNowIntent() as Any) is any LiveActivityIntent)`. This guards the conformance that keeps the sync in the app's process.

- [ ] **Step 2: Run them.** Expected: compile failure.

- [ ] **Step 3: Implement.**

- [ ] **Step 4: Run the whole iOS suite.** Expected: all pass.
  - Mutation: remove the `LiveActivityIntent` conformance, and watch the test fail. Restore it.
  - Build the app with the extension again.
  - On the simulator, run `xcrun simctl spawn <id> log stream` while running the shortcut from the Shortcuts app, if that is reachable. Otherwise ledger it as a device check for Vincent. The spec's fallback (button opens the app, then syncs) is built only if Vincent's device check shows the intent does not run with the app quit — a follow-up, not this PR.

- [ ] **Step 5: Commit** `feat(widgets): sync button and Siri questions`.

### Task 6: Docs

- [ ] `ARCHITECTURE_EN.md` and `ARCHITECTURE.md`:
  - a « Widgets and Siri » section covering the snapshot flow, the App Group, why there is no SQLite in the extension, and the `LiveActivityIntent` rationale with the device caveat;
  - the extension target goes in the targets table.
- [ ] `README.md`: a Features row for the widgets and Siri, and the project layout gains `WidgetShared/` and `Widgets/`.
- [ ] Commit `docs: widgets and Siri`.

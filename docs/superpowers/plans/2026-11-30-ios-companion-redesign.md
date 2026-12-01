# iOS Companion Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Put the iOS companion on the Mac's "Cockpit" design system, with a narrow and a real wide layout per screen, rotating freely, on iPhone and iPhone Duo.

**Architecture:** The design system moves from `HealthCheck/Views/Design/` to `HealthCheckShared/Design/` and becomes cross-platform (colours, chart readout). The iOS shell and every screen decide their layout from measured width only (`CompanionLayout`), never from the device model or size class. Analysis code is untouched except one additive series (`recentDays`) on the Home snapshot.

**Tech Stack:** SwiftUI, Swift Charts, MapKit, XCTest, XcodeGen, GRDB (unchanged).

**Spec:** `docs/superpowers/specs/2026-11-30-ios-companion-redesign-design.md`

## Global Constraints

- iOS 17.0 and macOS 15.0 deployment targets; Swift 5.9 language mode; zero new compiler warnings on either scheme.
- After moving or adding files: `xcodegen generate` (sources are declared by path; `HealthCheckShared/` is compiled by both targets).
- macOS tests: `xcodebuild test -scheme HealthCheck -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO` (363 green before this work).
- iOS tests: `xcodebuild test -scheme HealthCheckCompanion -destination 'platform=iOS Simulator,name=iPhone 18 Pro'` **without** `CODE_SIGNING_ALLOWED=NO` (123 green before this work). Add `-collect-test-diagnostics never` during mutation runs.
- Every new test is seen failing first (mutate or omit the code, watch it fail, restore). Tests never call `Date()`; fixed dates and calendars only.
- UI strings in French with full accents; code, commits, docs in English; conventional commits; no `Co-Authored-By` trailer.
- No device-model detection anywhere. Layout thresholds: wide ≥ **600 pt**; sidebar visible by default ≥ **900 pt**; iOS side columns **260 pt** (Mac stays 300 pt).
- The app supports portrait, landscape left and landscape right on every iPhone; rotating or folding keeps the current section, the selected workout and the scroll context.
- No change to engines, thresholds, formulas (`docs/METHODOLOGY.md`), sync, pairing, HealthKit reading or storage.
- The Mac app must look identical after the move.
- Once a shared component replaces an iOS-only view, the iOS-only view is deleted.
- Every screen keeps or gains pull-to-refresh (`.refreshable`) reloading its own view model; every current empty/loading/error message is kept verbatim.

## Review Focus

- **Vertical scroll starting on a chart** — a user scrolling a screen whose finger lands on a chart must scroll the screen; only a horizontal drag (or press-and-hold then drag) scrubs. Pinned by the manual check in Task 2 Step 6, repeated in each screen task's screenshot step.
- **Rotation or fold while on a sub-screen** (Séances, Tendances, Corrélations, a pushed workout) — the user lands on the same content, not on a tab root. Pinned by `test_layoutTransition_keepsSectionAndSelection` (Task 3) and the workout-selection test (Task 6).
- **Width exactly at a threshold** (600 pt, 900 pt) and the sidebar-visible detail width (~630 pt on the Duo in landscape) — must give the wide layout, never flicker. Pinned by the boundary tests in Task 3.
- **Empty local store** (fresh install, no Santé permission, no pairing) — every screen shows its existing empty-state message in the new chrome, no blank card, no crash. Pinned by each screen task's screenshot step with an empty fixture, and `test_recentDays_emptyStoreGivesSevenZeroDays` (Task 4).
- **Dark mode contrast of state colours on iOS** — `HCColor.good/caution/alert` must resolve to the dark variant in dark appearance. Pinned by `test_stateColours_resolveDistinctLightAndDarkVariants` (Task 1).

---

### Task 1: Move the design system to `HealthCheckShared/Design/`, cross-platform

**Files:**
- Move: `HealthCheck/Views/Design/Theme.swift` → `HealthCheckShared/Design/Theme.swift`
- Move: `HealthCheck/Views/Design/Components/*.swift` (Bars, ChartCard, ContributorRow, Feedback, ScoreRing, SectionHeader, StatTile) → `HealthCheckShared/Design/Components/`
- Test: `CompanionTests/DesignSystemIOSTests.swift` (new)

**Interfaces:**
- Produces (unchanged names, now compiled on iOS too): `HCSpacing`, `HCRadius`, `HCLayout`, `HCType`, `HCState`, `HCColor`, `HCFormat`, `hcCard()`, `hcHeroCard(tint:)`, `hcInset()`, `hcScreen()`, `\.hcStaticRender`, `SectionHeader`, `ScreenHeader`, `StatTile`, `Sparkline`, `DeltaBadge`, `ScoreRing`, `ProgressRing`, `ScoreBar`, `ContributorRow`, `MissingContributorRow`, `ZoneBars`, `PhaseBar`, `PhaseSegment`, `ChartCard`, `HoverPoint`, `chartHoverReadout(points:tint:format:dateFormat:)`, `SeriesStatsStrip`, `InlineAlert`, `EmptyState`, `StatusPill`, `Tag`, `StatText`.
- Produces: `HCColor.screenBackground: Color` (macOS: `.clear`, the window default; iOS: `systemGroupedBackground`).
- Produces: `HCLayout.sideColumnWidth` = 300 on macOS, 260 on iOS. `windowMinWidth/Height` exist on macOS only.

- [ ] **Step 1: Take the Mac reference snapshots** — Debug-build the Mac app and run it with `HC_SNAPSHOT_DIR=<scratch>/before` (see `HealthCheck/Debug/SnapshotRunner.swift`; command in `MEMORY.md`). Expected: 16 PNG files, none empty.
- [ ] **Step 2: Write the failing test** `DesignSystemIOSTests.test_stateColours_resolveDistinctLightAndDarkVariants`: for each of `HCColor.good/caution/alert`, `UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))` and `.dark` give the spec RGB values within 0.01 — good light (0.16, 0.60, 0.38) dark (0.36, 0.78, 0.52); caution light (0.88, 0.54, 0.08) dark (0.98, 0.70, 0.30); alert light (0.82, 0.24, 0.26) dark (0.96, 0.44, 0.44). Also `test_sideColumnWidth_is260OnIOS`.
- [ ] **Step 3: Run it to verify it fails** — iOS test command, `-only-testing:HealthCheckCompanionTests/DesignSystemIOSTests`. Expected: compile failure (`HCColor` unknown on iOS).
- [ ] **Step 4: Move the files** with `git mv`, run `xcodegen generate`. Make `HCColor` cross-platform behind `#if os(macOS)` / `#else`: macOS keeps today's `NSColor` providers and surfaces verbatim; iOS uses `UIColor { traits in … }` with the same RGB values and the surfaces `secondarySystemGroupedBackground` / `separator` / `tertiarySystemFill`. Guard `windowMinWidth/Height` and the `NSAppearance` extension with `#if os(macOS)`. On iOS, `hcScreen()` pads `HCSpacing.lg` when `\.isWideLayout` is false and `HCSpacing.xl` when true (macOS unchanged). In `ChartCard.swift`, wrap the `onContinuousHover` body in `#if os(macOS)` (iOS gets its readout in Task 2; until then the modifier returns `content` on iOS).
- [ ] **Step 5: Run the iOS tests** — Expected: all pass, including the two new ones. Mutate one dark RGB value, see the test fail, restore.
- [ ] **Step 6: Run the macOS tests and retake the snapshots** to `<scratch>/after` — Expected: 363 green; each `after` PNG visually identical to its `before` twin (compare side by side; pixel diff with `sips`/Python allowed).
- [ ] **Step 7: Commit** — `refactor(design): share the design system with the iOS companion`

### Task 2: Touch readout for charts

**Files:**
- Modify: `HealthCheckShared/Design/Components/ChartCard.swift`
- Test: `CompanionTests/ChartReadoutTests.swift` (new)

**Interfaces:**
- Produces: `enum ChartReadout { static func nearest(to date: Date, in points: [HoverPoint]) -> HoverPoint? }` — the point with the smallest absolute time distance; ties go to the earlier point; empty input → `nil`. The macOS hover modifier calls it instead of its private `nearest`.
- Produces: `View.chartReadout(points: [HoverPoint], tint: Color, format: @escaping (Double) -> String, dateFormat: @escaping (Date) -> String) -> some View` — hover on macOS, touch on iOS, same rule mark / point / callout drawing. `chartHoverReadout(...)` stays as a macOS-compatible alias so Mac call sites don't change.

- [ ] **Step 1: Write the failing tests** `test_nearest_picksClosestPoint` (points at 1, 3, 7 Nov; query 4 Nov 10:00 → 3 Nov), `test_nearest_tieGoesToEarlierPoint` (points 1 and 3 Nov, query 2 Nov 00:00 → 1 Nov), `test_nearest_emptyIsNil`. Fixed dates from `DateComponents`, calendar `Europe/Paris`.
- [ ] **Step 2: Run them to verify they fail** — Expected: `ChartReadout` not defined.
- [ ] **Step 3: Implement `ChartReadout.nearest`**, make the macOS modifier use it.
- [ ] **Step 4: Run the tests** — Expected: PASS; mutate the tie rule, see `test_nearest_tieGoesToEarlierPoint` fail, restore.
- [ ] **Step 5: Implement the iOS branch of `chartReadout`** with `chartXSelection(value: $selectedDate)` feeding `ChartReadout.nearest`, drawing the same overlay as macOS.
- [ ] **Step 6: Check scrolling in the simulator** — on iPhone 18 Pro, a screen with a chart inside a `ScrollView` (use the current Tendances screen): a vertical swipe starting on the chart scrolls the screen; a horizontal drag shows the readout. If the vertical swipe is captured, replace `chartXSelection` by a `chartGesture` that activates on press-and-hold (`LongPressGesture(minimumDuration: 0.3)` sequenced with `DragGesture`) — never tap-to-show. Record which variant shipped in the commit message.
- [ ] **Step 7: Run both test suites** — Expected: iOS and macOS green.
- [ ] **Step 8: Commit** — `feat(design): read chart values by touch on iOS`

### Task 3: Layout rules, rotation, shell and fixture data

**Files:**
- Modify: `Companion/Views/CompanionLayout.swift`
- Modify: `Companion/CompanionRootView.swift`
- Modify: `project.yml` (`UISupportedInterfaceOrientations`)
- Modify: `Companion/LocalStore.swift` (DEBUG fixture seeding)
- Test: `CompanionTests/CompanionLayoutTests.swift` (new), `CompanionTests/CompanionSectionTests.swift`

**Interfaces:**
- Consumes: Task 1's `HCColor.screenBackground`, `ScreenHeader`, `StatusPill`.
- Produces: `CompanionLayout.isWide(width: CGFloat) -> Bool` (≥ 600), `CompanionLayout.shell(width: CGFloat) -> CompanionShell` with `enum CompanionShell: Equatable { case tabs, sidebar(visibleByDefault: Bool) }` (< 600 tabs; 600..<900 sidebar hidden; ≥ 900 sidebar visible), `CompanionLayout.sidebarVisibleMinimumWidth: CGFloat = 900`.
- Produces: `CompanionSection.restored(from rawValue: String) -> CompanionSection` used by both shells, and a `@SceneStorage("companion.workout")` selected-workout id that Task 6 reads.
- Produces: `CompanionScreenHeader(section: CompanionSection, verdict: String?, tint: Color?)` — eyebrow `HCFormat.longDate` + optional verdict, via `ScreenHeader`. Each screen task supplies its verdict.
- Produces: environment `\.companionSyncStatus: CompanionSyncStatus` (`.unpaired`, `.paired(lastSync: Date?)`) with `text(relativeTo now: Date) -> String` ("Non appairé", "Mac · il y a 2 heures", "Mac · jamais synchronisé") and `state(relativeTo now: Date) -> HCState` (unpaired neutral, never synced caution, < 36 h good, < 4 days caution, else alert) — functions of an injected `now`, not stored properties.

- [ ] **Step 1: Write the failing tests** in `CompanionLayoutTests`: `test_isWide_boundaryAt600` (599.5 false, 600 true), `test_shell_tabsBelow600`, `test_shell_sidebarHiddenFrom600To899` (600, 669, 874, 899.5 → `.sidebar(visibleByDefault: false)`), `test_shell_sidebarVisibleFrom900` (900, 951, 1366 → true), `test_detailBesideSidebarOnDuoLandscapeIsWide` (`isWide(width: 951 - 320)` true), `test_syncStatus_text` (unpaired → "Non appairé"; paired nil → "Mac · jamais synchronisé"; paired 2 h before a fixed `now` → "Mac · il y a 2 heures", using `HCFormat.relative` with an injected `now`), and in `CompanionSectionTests` `test_layoutTransition_keepsSectionAndSelection` (every section's raw value restores to itself; sub-screens map to their tab in `.tabs` and to themselves in `.sidebar`). Plus `test_supportedOrientations_includePortraitAndBothLandscapes` reading `Bundle.main.infoDictionary?["UISupportedInterfaceOrientations"]`.
- [ ] **Step 2: Run them to verify they fail** — Expected: missing symbols; orientation test fails on today's portrait-only plist.
- [ ] **Step 3: Implement** the `CompanionLayout` functions, `CompanionShell`, `CompanionSyncStatus`, `CompanionScreenHeader`; set `UISupportedInterfaceOrientations` to portrait, landscape left, landscape right in `project.yml`, `xcodegen generate`.
- [ ] **Step 4: Rewrite `CompanionRootView` shell** — measure the scene width once at the root (`onGeometryChange`), switch on `CompanionLayout.shell(width:)` instead of `horizontalSizeClass`; for `.sidebar(visibleByDefault:)` drive `NavigationSplitView(columnVisibility:)` from it (`.detailOnly` when hidden; selecting a row in the hidden case closes the sidebar again); sidebar footer shows `StatusPill` from `companionSyncStatus`; detail and tab roots use `HCColor.screenBackground`. Settings button placement unchanged. On wide layouts the large navigation title is hidden (`.navigationBarTitleDisplayMode(.inline)` with an empty title) because `CompanionScreenHeader` carries it; narrow layouts keep the inline title for back navigation.
- [ ] **Step 5: Add DEBUG fixture seeding** in `LocalStore.init`: `#if DEBUG`, if environment `HC_FIXTURE_DB` is set and no `HC_FIXTURE_DONE` marker exists in the base directory, copy that file over `health.sqlite` (and `routes/` from `HC_FIXTURE_ROUTES` if set) before opening, then write the marker. Nothing of it compiles in Release. Launch with `xcrun simctl launch --terminate-running-process <device> fr.vincentlauriat.healthcheck.companion` with `SIMCTL_CHILD_HC_FIXTURE_DB=<copy of ~/Library/Application Support/HealthCheck/health.sqlite>`; an empty fixture is a fresh `HealthStore(path:)` file.
- [ ] **Step 6: Run both test suites** — Expected: green; mutate 600 → 601 and 900 → 899, see the boundary tests fail, restore.
- [ ] **Step 7: Screenshot the shell** on iPhone 18 Pro portrait and landscape, iPhone Duo folded, unfolded portrait and unfolded landscape (`xcrun simctl io <udid> screenshot <file>`; find how the Duo simulator folds/unfolds — `simctl` or Simulator menu — and note it in `MEMORY.md`). Expected: tabs on narrow portrait; sidebar collapsed at 669/874 pt; sidebar visible on the Duo in landscape; rotating keeps the section.
- [ ] **Step 8: Commit** — `feat(companion): width-driven shell, free rotation, fixture data for captures`

### Task 4: Accueil

**Files:**
- Modify: `Companion/CompanionAdvisorViewModel.swift` (`CompanionHomeSnapshot.recentDays`, `@Published recentDays`)
- Modify: `Companion/CompanionAdvisorView.swift` (rewrite; split sub-views into `Companion/Views/Home/` if it exceeds ~300 lines)
- Test: `CompanionTests/CompanionAdvisorViewModelTests.swift`

**Interfaces:**
- Consumes: `PeriodSummaryEngine.lastDays(count:store:resolver:calendar:now:) throws -> [DaySummary]`, `DashboardViewModel.recentDayCount` (7).
- Produces: `CompanionAdvisorViewModel.recentDays: [DaySummary]` (empty on failure, like the other published values).

- [ ] **Step 1: Write the failing tests** `test_refresh_publishesSevenRecentDaysOldestFirst` (fixed `now` = 30 Nov 2026 23:00 Europe/Paris, steps on 24 and 30 Nov; expect 7 days, first `day` = 24 Nov, last = 30 Nov, steps 1 000 and 2 000 at those ends, zero between) and `test_recentDays_emptyStoreGivesSevenZeroDays`.
- [ ] **Step 2: Run them to verify they fail** — Expected: `recentDays` not a member.
- [ ] **Step 3: Implement** — add `recentDays` to the snapshot, compute it in `defaultCompute` exactly as `DashboardViewModel` does, publish it in `apply`, clear it in the failure branch.
- [ ] **Step 4: Run the tests** — Expected: PASS; drop the `apply` assignment, see the first test fail, restore.
- [ ] **Step 5: Rewrite the view** per the spec's Accueil sketch: narrow = header with date + sync status, headline sentence (daily advice) with tier colour bar, readiness hero (`ScoreRing(.medium)` or `ProgressRing` + `ContributorRow`/`MissingContributorRow`), "Aujourd'hui" compact `StatTile`s with `sparkline` from `recentDays`, "Cette semaine" tiles with `delta`, observations rows, VO₂max tile, links to Tendances and Corrélations. Wide = headline across, hero beside the 260 pt "Aujourd'hui" column, then observations and week full width. Tooltip information (component share, sample depth) shown inline as secondary text on iOS. Keep every current empty/loading/unavailable message verbatim, via `EmptyState`/`InlineAlert`.
- [ ] **Step 6: Build, run iOS tests, screenshot** the five device states (light and dark) with the real fixture and with the empty fixture. Expected: verdict → contributors → history readable in each; no clipped text; vertical scroll works over the sparklines.
- [ ] **Step 7: Commit** — `feat(companion): Home on the shared design system`

### Task 5: Activité and Sommeil

**Files:**
- Modify: `Companion/Views/CompanionActivityView.swift`, `Companion/Views/CompanionSleepView.swift`

**Interfaces:**
- Consumes: shared `ActivityViewModel`, `SleepViewModel` (unchanged), Task 1–3 components, `chartReadout`.

- [ ] **Step 1: Rewrite Activité** — hero `ScoreRing(.medium)` + `ZoneBars` + kcal / exercise line; 14-day `ChartCard` coloured by intensity with `chartReadout`; wide: hero and chart side by side (an `HStack`; `AdaptiveColumns` was later removed). Verdict in `CompanionScreenHeader` = the day's score label.
- [ ] **Step 2: Rewrite Sommeil** — eyebrow = night date; hero `ScoreRing(.medium)` + `PhaseBar` + four small stats (durée, profond, REM, réveils — "REM" kept, as on the Mac); 14-night stacked `ChartCard` with readout; averages as `StatTile`s; wide: hero beside averages, chart full width.
- [ ] **Step 3: Build, run iOS tests, screenshot** both screens in the five device states, light/dark, real and empty fixture. Expected: existing empty-state messages unchanged.
- [ ] **Step 4: Commit** — `feat(companion): Activity and Sleep on the shared design system`

### Task 6: Entraînement and Séances

**Files:**
- Modify: `Companion/Views/CompanionTrainingView.swift`, `Companion/Views/CompanionWorkoutsView.swift`, `Companion/Views/CompanionRouteMapView.swift`
- Create (if needed for size): `Companion/Views/Workouts/WorkoutDetailView.swift`
- Test: `CompanionTests/WorkoutsViewModelTests.swift`

**Interfaces:**
- Consumes: Task 3's `@SceneStorage("companion.workout")` selected id; shared `TrainingViewModel`, `WorkoutsViewModel`.
- Produces: `WorkoutsViewModel.workout(withID: String) -> WorkoutRow?` lookup only if the view model has no equivalent today (check first; the view model lives in `HealthCheckShared/ViewModels/`, and any addition must keep the Mac green).

- [ ] **Step 1: Write the failing test** `test_selectedWorkout_resolvesAfterReload` (load fixture workouts, look one up by its stored id, reload, look up again → same workout) if Step "Produces" requires a new lookup; otherwise skip to Step 3 and note why.
- [ ] **Step 2: Run, implement, rerun** — Expected: fail, then PASS; mutate the lookup, see it fail, restore.
- [ ] **Step 3: Rewrite Entraînement** — hero race name + J−N (`HCType.display`) + plan state, or the current "no plan yet" message; this week's sessions as `hcInset` rows with done state; charge and VO₂max tiles; upcoming weeks as `DisclosureGroup`s; "Voir mes séances ›". Wide: hero across, sessions beside charge + VO₂max. Plan read-only.
- [ ] **Step 4: Rewrite Séances** — narrow: week tiles, 12-week volume `ChartCard` with readout, list grouped by week, push to detail (map if route, stat grid). Wide: in-screen master–detail (`HStack`, list 260 pt, detail fills); nothing selected → overview. Selection stored in `companion.workout`, so fold/rotate keeps it (pushed when narrow).
- [ ] **Step 5: Build, run both test suites, screenshot** both screens in the five device states; rotate the Duo with a workout selected. Expected: same workout shown after rotation and after fold.
- [ ] **Step 6: Commit** — `feat(companion): Training and Workouts on the shared design system`

### Task 7: Tendances, Corrélations, Corps

**Files:**
- Modify: `Companion/Views/CompanionTrendsView.swift`, `Companion/Views/CompanionCorrelationsView.swift`, `Companion/Views/CompanionBodyView.swift`

- [ ] **Step 1: Rewrite Tendances** — period picker in `SectionHeader` trailing; `ChartCard`s with `chartReadout` and `SeriesStatsStrip`; one column narrow, two-column grid wide.
- [ ] **Step 2: Rewrite Corrélations** — current intro wording; one card per pair with `r` and a strength meter (`ScoreBar` on |r| × 100, neutral tint); one / two columns.
- [ ] **Step 3: Rewrite Corps** — hero weight (`HCType.display`) + 30-day `DeltaBadge` + trend verdict; `PhaseBar` composition when body fat exists; weight chart with readout; goal trajectory when present; no Withings/Sankey; wide: hero beside tiles, chart full width.
- [ ] **Step 4: Build, run iOS tests, screenshot** the three screens in the five device states, light/dark, real and empty fixture.
- [ ] **Step 5: Commit** — `feat(companion): Trends, Correlations and Body on the shared design system`

### Task 8: Réglages, cleanup, full verification, docs

**Files:**
- Modify: `Companion/CompanionSyncView.swift`
- Delete: `Companion/Views/CompanionScoreRingView.swift`, `Companion/Views/CompanionPlaceholderView.swift` (if unused), any other iOS-only view superseded by a shared component
- Modify: `README.md`, `ARCHITECTURE_EN.md`, `ARCHITECTURE.md`, `docs/companion-setup.md` (if it shows screens)

- [ ] **Step 1: Restyle Réglages** — eyebrow sections, `StatusPill` for pairing state and last sync; same actions, same confirmation dialog texts.
- [ ] **Step 2: Delete superseded views**, `xcodegen generate`; `grep` shows no reference left.
- [ ] **Step 3: Full verification** — clean build of both schemes with zero warnings; macOS tests 363 green; iOS tests 123 + new, all green; Mac snapshots still identical to Task 1's `before`; the full screenshot matrix (9 screens × iPhone 18 Pro portrait/landscape × Duo folded portrait/landscape, unfolded portrait/landscape × light/dark), files checked non-empty and looked at.
- [ ] **Step 4: Docs** — README feature row and "iPhone (compagnon)" paragraph (design system, Duo, rotation), test counts; ARCHITECTURE EN + FR: shared design system section, width-driven shell and thresholds, rotation, DEBUG fixture seeding.
- [ ] **Step 5: Commit** — `feat(companion): restyle settings, drop superseded views, document the redesign`

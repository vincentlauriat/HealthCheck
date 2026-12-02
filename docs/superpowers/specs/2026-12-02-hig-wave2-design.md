# HIG wave 2 — polish (2026-12-02)

Wave 2 of the Apple HIG audit, after the accessibility wave
(`2026-12-01-a11y-wave1-design.md`). Goal: the details a reviewer notices
first — the first launch, the words, the icon, the Mac menu bar, the feel of
the controls, the privacy declaration — plus the two leftovers of wave 1
(Mac charts without a summary, metric tints below 3:1).

## Findings (verified in code on `main` adffb5b)

### 1. Health access is requested with no explanation

- `Companion/CompanionApp.swift:100` — `reader.requestAuthorization()` runs in
  the root `.task` at the very first launch: the system sheet is the first
  thing a new user sees, before anything says what the app does. Apple asks
  for context before a permission request.
- The same `.task` then ingests HealthKit data and registers background
  delivery (`:105-111`); both are pointless before authorization.
- The DEBUG fixture hook (`HC_FIXTURE_DB`, `:95`) already skips the request so
  that UI tests never see the system sheet.
- macOS: no HealthKit, but `HealthCheck/Views/ContentView.swift:26` starts the
  companion `SyncServer` at every launch. It is a Bonjour-advertised
  `NWListener` (`HealthCheck/Import/SyncServer.swift:28-29`), which raises the
  macOS 15 local-network prompt on first launch, out of context, even for a
  user who will never pair an iPhone. The Mac `Info.plist` has neither
  `NSLocalNetworkUsageDescription` nor `NSBonjourServices` (only the iOS target
  declares them, `project.yml:151-152`), so the prompt has no purpose string.

### 2. Wording

- Tutoiement in UI strings:
  `HealthCheckShared/ViewModels/CorrelationsViewModel.swift:54,60,72,78`
  (« ta FC repos », « ta HRV », « Ton activité … ton poids »),
  `HealthCheck/Views/CorrelationsView.swift:22` and
  `Companion/Views/CompanionCorrelationsView.swift:92` (« Sur tes … »),
  `Companion/Views/CompanionBodyView.swift:108` (« Vérifie que … »).
  Everything else is vouvoiement.
- Heart-rate variability has three names: « Variabilité cardiaque »
  (`HealthScoreEngine.swift:145,262`), « HRV »
  (`CorrelationsViewModel.swift:60,62`, `WellnessViews.swift:85` preview) and
  « VFC » (`HealthScoreEngine.swift:262`). `docs/METHODOLOGY.md:225` even
  states that the app uses « HRV ».
- VO₂max is written four ways: « VO2max » (`HomeSections.swift:158-160`,
  `LoadAndVO2Section.swift:91-93`, `VO2MaxEngine.swift:65,67`,
  `TrainingPlanner.swift:506`, `TrainingPlanProvider.swift:102`,
  `WeekSessionsSection.swift:14`), « VO₂ max » (`MetricStyle.swift:18`,
  `InsightsEngine.swift:89`, `TrendsView.swift:21`,
  `CompanionTrendsView.swift:71`), and « VO₂max » (section headers).
- Nothing prevents a regression: there is no check on UI strings.

### 3. The iOS icon has a single appearance

- `Companion/Assets.xcassets/AppIcon.appiconset/Contents.json` declares one
  1024 universal image. On iOS 18+ the dark and tinted home screens then
  derive a variant automatically, which darkens the whole pink gradient
  square instead of showing the artwork on dark.
- No vector source of the artwork is in the repository: variants have to be
  derived from `icon_1024.png` (white heart and arrows over a pink-to-violet
  gradient, pink ECG line inside the heart).

### 4. No Settings window on the Mac

- `HealthCheck/HealthCheckApp.swift` has only a `WindowGroup`: ⌘, does
  nothing and the application menu has no « Réglages… » item.
- The app has no preference toggle of its own. What a user configures today:
  the Withings account (`WithingsCard`) and the iPhone pairing
  (`CompanionCard`), both in Données › Sources connectées
  (`SourcesView.swift:22-27`), and Sparkle's automatic update check (Release
  only, stored by Sparkle in `SUEnableAutomaticChecks`).

### 5. No haptics on iOS

- No `sensoryFeedback` anywhere. Candidates where a haptic carries meaning:
  the two segmented period pickers (`CompanionTrendsView.swift:124`,
  `CompanionBodyView.swift:336`), the press-and-hold chart readout snapping
  to a new point (`ChartCard.swift`, `select(_:)`), and the outcome of a
  sync or a pairing (`CompanionViewModel.syncNow()` / `submitPairingCode`).

### 6. No privacy manifest

- No `PrivacyInfo.xcprivacy` in either target. Required-reason APIs used by
  the app's own code: `UserDefaults` (`Companion/CompanionViewModel.swift:40`,
  `HealthCheck/ViewModels/WithingsViewModel.swift:27`,
  `HealthCheck/ViewModels/CompanionViewModel.swift:18`) → `CA92.1`. No file
  timestamp, boot time, disk space or keyboard API (grep). GRDB and Sparkle
  ship their own manifests.
- No data leaves the user's devices for a third party: the iPhone sends to
  the user's own Mac over the local network, Withings data only flows in.
  No tracking, no tracking domains.

### 7. Two Mac charts without an accessibility summary

- `HealthCheck/Views/Training/PlanOverviewChart.swift:41` (planned vs run
  kilometres per week) and `HealthCheck/Views/Workouts/WorkoutsOverview.swift:60`
  (weekly volume by activity) carry no label and no value: VoiceOver walks
  every bar. Their iOS counterparts use `chartReadout`.

### 8. Metric tints below 3:1 in light mode

`MetricStyle` tints are system colours, used as the glyph of `IconBadge`
(tint at 13 % over the card) and as chart strokes. Worst contrast in light
mode over the card, the iOS screen, the Mac window and the badge fill
(iOS 18 system values; iOS 26 values are similar or lower):

| Tint | orange | mint | cyan | teal | green | red | pink | blue | brown | purple | indigo |
|---|---|---|---|---|---|---|---|---|---|---|---|
| ratio | 1.97 | 1.90 | 2.26 | 2.29 | 1.99 | 2.99 | 3.04 | 3.40 | 3.06 | 3.53 | 4.71 |

Several more are hard-coded at call sites (`StatTile(style: MetricStyle(…
tint: .blue))`, `IconBadge(tint: .cyan)` in `WithingsCard`, `.blue` in
`CompanionCard`, body fat / lean colours in `BodyView` and
`CompanionBodyView`, Mac sidebar section tints in `NavigationModel`).

## Approach

1. **Onboarding (iOS).** A three-part screen shown once before any HealthKit
   call: what the app does, which Health data it reads and why, where the
   data goes (iPhone and the user's own Mac on the local network, no cloud).
   « Continuer » then runs the existing start-up sequence (authorization,
   local ingest, background delivery). Shown when not yet completed
   (`@AppStorage`) **and** HealthKit says the request is still needed
   (`statusForAuthorizationRequest` → `.shouldRequest`), so users who already
   answered the system prompt never see it. Pure decision
   `CompanionOnboarding.shouldShow(completed:requestStatus:fixture:)`.
   Fixture runs skip it; `HC_FIXTURE_ONBOARDING=1` forces it (UI test,
   screenshots), and under the fixture « Continuer » never calls HealthKit.
   **Mac:** add the local-network purpose string and Bonjour service to the
   Mac `Info.plist`; start the sync server at launch only when an iPhone is
   paired, otherwise when the user starts a pairing — the prompt then
   appears right after the user asked for it.
2. **Wording.** Vouvoiement everywhere. **VFC** is the short name, « variabilité
   de la fréquence cardiaque » the long form where there is room (component
   explanations, correlation question); « VO₂max » (subscript, no space)
   everywhere in UI. Identifiers unchanged. A Mac unit test scans every string
   literal of `Companion/`, `HealthCheck/`, `HealthCheckShared/` for
   « VO2max », « VO2 max », « VO₂ max », « HRV » and the tutoiement pronouns
   and sentence-initial singular imperatives.
3. **Icons.** Dark and tinted variants derived from `icon_1024.png` by a
   committed script (`Scripts/make-icon-variants.py`): the white artwork is
   extracted by its whiteness; dark = artwork filled with the icon's own
   gradient over a transparent background; tinted = the artwork in grayscale
   luminance over transparent. The ECG line stays a cut-out. Declared with
   `appearances: luminosity dark / tinted` in `Contents.json`.
4. **Mac Settings.** A SwiftUI `Settings` scene with two tabs: « Sources »
   (the existing `WithingsCard` and `CompanionCard`, same view models) and
   « Mises à jour » (Sparkle's automatic check and « Rechercher maintenant »,
   Release only — DEBUG shows that updates are disabled in development builds).
5. **Haptics.** `.sensoryFeedback(.selection)` on the two segmented period
   pickers and on the readout snapping to a new point; success / error on the
   outcome of a sync or a pairing, decided by a pure, tested
   `CompanionFeedback` mapping. The system turns them off when the user
   disabled system haptics.
6. **Privacy manifest.** One `PrivacyInfo.xcprivacy` per app target
   (`Companion/`, `HealthCheck/`): `NSPrivacyTracking` false, no tracking
   domains, no collected data types, `NSPrivacyAccessedAPICategoryUserDefaults`
   with `CA92.1`. A unit test per platform reads it from the host bundle.
7. **Mac charts.** Volume chart: the same `chartHoverReadout` as iOS (weekly
   totals). Plan overview: a pure `PlanOverviewChart.accessibilitySummary`
   (planned weeks, peak week, run vs planned on the weeks started), set as
   the chart's label and value, with a `SeriesChartDescriptor` audio graph of
   the planned kilometres.
8. **Metric tints.** `HCColor.Metric` tokens (four variants, same
   `Token` mechanism) for the eleven hues: light values darkened toward black
   until ≥ 3.3:1 on every light surface including the badge fill, increased
   contrast ≥ 4.6:1, dark values the system dark ones lightened where needed.
   `MetricStyle` and every hard-coded metric tint use them. Contrast tests
   (iOS and Mac) iterate over every `MetricStyle` and every token.

## Non-goals (wave 3)

Widgets, Siri / App Shortcuts, Apple Watch, iPad layouts, localisation into
other languages, a vector redraw of the icon, sleep phase and plan-phase
chart colours.

## Outcome (2026-12-02)

What shipped differs from the approach above on these points:

- **Twelve metric hues**, not eleven: gray (the Mac « Os » tile) joined the
  tokens. Light values sit at about 3.3:1 on the worst surface; the
  darkened orange (`#AB6400`) stays lighter and yellower than `caution`
  (`#925300`).
- **One HRV spelling more.** A correlation question read « votre
  variabilité cardiaque (VFC) »; it now says « votre VFC », and the lint
  test also rejects « variabilité cardiaque ».
- **Mac Settings screenshots** are the two tabs rendered by
  `SnapshotRunner`, not the live ⌘, window: launching the real app would
  have run a Withings sync into the user's database.
- **Not verified on hardware:** the dark and tinted icon on a home screen
  (the simulator's icon style stays light) and the haptics (the simulator
  has none).
- **Onboarding UI test** first failed on a real bug (an identifier on the
  whole screen masked the button's own), not on a deliberate mutation.

# iOS Companion Redesign — "Cockpit" on iPhone and iPhone Duo

## Intent

The macOS app moved to the "Cockpit" design system in v1.3.0
(`docs/superpowers/specs/2026-11-29-macos-ui-redesign-design.md`). The iOS
companion was explicitly left out and still renders the older card stack:
system `GroupBox`-like cards, ad-hoc fonts, its own score ring
(`CompanionScoreRingView`), no sparklines, no state-colour discipline. The
two apps show the same numbers through two different visual languages.

This pass makes the iPhone app read as the same product as the Mac, on two
kinds of screen:

- **Narrow**: a classic iPhone or the outer screen of an iPhone Duo
  (foldable), in portrait. One column, tabs. In landscape these screens are
  wider than 600 pt and take the wide layouts.
- **Wide**: the inner screen of an unfolded iPhone Duo (almost square, in
  any orientation), and by the same rule an iPad or a wide split. A real large-screen layout that
  reuses the Mac's arrangements (master–detail, side-by-side hero, chart
  grids), not the phone's cards spread over two columns.

Approved by Vincent on 2026-11-30. Decided by Vincent: option A (real large-screen layouts on the unfolded
Duo) and approach 1 (one shared design system).

## Goals

- One design system compiled by both targets, living in
  `HealthCheckShared/Design/`.
- All eight iOS screens rewritten on it, each with a narrow and a wide
  layout: Accueil, Activité, Sommeil, Entraînement, Séances, Tendances,
  Corrélations, Corps. Réglages (pairing) restyled lightly.
- Same hierarchy as the Mac on every screen: **verdict → contributors →
  history**. Typography carries the hierarchy; state colours only judge;
  one hero card per screen.
- The Mac's signature carried over: the Home headline sentence beside the
  readiness ring, and seven-day sparklines on the Home metric tiles.
- Charts readable by touch: drag a finger along a chart to read date and
  value, without breaking vertical scrolling.
- Folding or unfolding the Duo changes the layout only — never the content,
  never the section the user is on (existing `@SceneStorage` behaviour kept).

## Non-goals

- No new analysis, no change to engines, thresholds or formulas
  (`docs/METHODOLOGY.md` untouched). The single exception is additive: the
  Home snapshot gains the seven-day series the sparklines need (see Accueil).
- No visual change to the macOS app beyond what moving the design system
  forces (it must look identical after the move).
- No change to sync, pairing, HealthKit reading or storage.
- No widgets, Live Activities, Apple Watch app, or App Store/TestFlight work.

## Anti-goals (failure even if it works)

- Detecting the device model (`iPhone Duo`) anywhere. Layout is decided by
  the width actually available, as `CompanionLayout` already does.
- Two sets of content for folded and unfolded: the same facts must appear in
  both, only arranged differently.
- A Mac regression: any change in the Mac's look, tests or build.
- A chart gesture that captures vertical scrolling: a user scrolling a
  screen must never get stuck in a chart.
- Duplicated components: once a shared component exists, the iOS-only
  equivalent (`CompanionScoreRingView`, ad-hoc cards) is deleted.

## Constraints

- **Orientation (decided by Vincent).** The app rotates freely on every
  screen — classic iPhone, folded Duo and unfolded Duo — in portrait,
  landscape left and landscape right ("peu importe le sens"). Today
  `project.yml` locks the app to portrait (`UISupportedInterfaceOrientations`);
  the lock is replaced by the three orientations. Consequence (author's
  call): layout still follows measured width only, so a classic iPhone in
  landscape (~874 pt wide, ~400 pt tall) gets the wide layouts with the
  sidebar collapsed, exactly like the unfolded Duo in portrait. Rotating
  must keep the current section, the selected workout and the scroll
  context, like folding does.

- iOS 17.0 deployment target, macOS 15.0, Swift 5.9 language mode, XcodeGen
  (`xcodegen generate` after adding/moving files; `project.yml` declares
  sources by path, so `HealthCheckShared/Design/` is picked up by both
  targets once it lives under `HealthCheckShared/`).
- Interface strings in French with full accents; code, commits, docs in
  English.
- Test conventions in `CLAUDE.md`: macOS tests with
  `CODE_SIGNING_ALLOWED=NO`, iOS tests without it. Any regression test must
  have been seen failing against the bug it guards.
- Analysis code never reads `Date()`; `today`/`calendar` are parameters.

## Approaches considered

1. **One shared design system (chosen).** Move `HealthCheck/Views/Design/`
   to `HealthCheckShared/Design/`, make its few platform-specific parts
   cross-platform, build each iOS screen with a narrow and a wide layout.
   One change to the design benefits both apps; the wide layouts reuse the
   Mac's arrangements. Cost: every design-system change must build and test
   on both targets.
2. **A separate iOS design system** in `Companion/Design/`, written for touch
   from scratch. Leaves the freshly released Mac untouched, but duplicates
   ~1 000 lines and lets the two apps drift apart again — the problem this
   pass exists to fix.

Dropped early: copying the files into the Companion target (two copies that
diverge), a separate Swift package (heavy for a single repo), a dedicated
"unfolded" app mode (duplicates every screen).

## Design system move (`HealthCheckShared/Design/`)

Move `Theme.swift` and `Components/` as they are. Only these parts are
macOS-specific today and change:

- **`HCColor`** — `good`, `caution`, `alert` are built from
  `NSColor(name:dynamicProvider:)`. Make them dynamic on both platforms with
  the same RGB values (light / dark): `NSColor` provider on macOS,
  `UIColor { traits in … }` on iOS, behind `#if os(macOS)`. Surfaces map to
  each platform's semantic colours:

  | Token | macOS (unchanged) | iOS |
  |---|---|---|
  | `cardFill` | `controlBackgroundColor` | `secondarySystemGroupedBackground` |
  | `cardStroke` | `separatorColor` | `separator` |
  | `insetFill` | `quaternarySystemFill` | `tertiarySystemFill` |
  | screen background | window default | `systemGroupedBackground` |

- **Chart readout** (`ChartCard.swift`, `onContinuousHover`) — keep the
  hover readout on macOS exactly as is. On iOS, drive the same rule mark,
  point and callout from Swift Charts' `chartXSelection(value:)` (iOS 17),
  which scrubs on a horizontal drag and leaves vertical scrolling to the
  `ScrollView`. This must be checked first in the simulator inside a
  scrolling screen. If it captures vertical drags, fall back to
  **press-and-hold then drag** (the Santé/Bourse pattern) through a custom
  `chartGesture`; a plain tap-to-show is not acceptable (author's call).
  *Outcome (2026-12-01, XCUITest, fresh simulator; on-chart vertical drags
  that did not scroll):* SwiftUI `chartGesture` (long press sequenced
  before a drag) 2 in 2; default gesture 1 in 12; the shipped
  press-and-hold, a `UILongPressGestureRecognizer` through
  `UIGestureRecognizerRepresentable` on a `chartOverlay` (iOS 18+; iOS 17
  keeps the default), 1 in 19. Earlier runs on a degraded simulator showed
  the default at 2 in 7. The default and the shipped gesture are not
  statistically distinct: whether to keep press-and-hold is open. Extract the shared part — choosing the nearest point to a
  date — into a pure function so it can be unit-tested once for both
  platforms. Builder's call: one modifier with `#if os` inside, or two
  modifiers behind one name.
- **`.help(...)` tooltips** (`StatTile`, `ContributorRow`) — compile on iOS
  but show nothing on touch. Where a tooltip carries information the user
  needs (the share of a component in the score, the number of samples), the
  iOS layout shows it inline as secondary text instead. Pure decoration
  tooltips stay macOS-only.
- **`HCLayout`** — `windowMinWidth/Height` stay macOS-only. `hcScreen()`
  keeps its centred, width-capped content (1 180 pt); on iOS its padding is
  `HCSpacing.lg` on narrow screens and `HCSpacing.xl` on wide ones.
- **`CompanionLayout`** (wide ≥ 600 pt, `WideOrNarrow`,
  `measuringWideLayout()`; `AdaptiveColumns` was removed once no screen used
  it) stays the single layout rule on iOS; it can stay
  in `Companion/Views/` (iOS-only).

**Verification of the move**: the Mac's 16 development snapshots
(`HC_SNAPSHOT_DIR`, see `MEMORY.md`) are taken before and after, on the same
database, and compared; they must be visually identical. macOS tests stay
green (363).

## Navigation shell (`CompanionRootView`)

**Widths that matter.** The Duo's inner screen is about 669 × 951 pt in
portrait (simulator profile: 2007 × 2853 px @3x). A permanently visible
sidebar (~320 pt) would leave the detail column about 350 pt — below the
600 pt wide threshold, so the wide layouts would never appear on the device
they are designed for. Hence (author's call, from the intent above):

- The shell chooses tabs or sidebar on **measured width**, like the screens,
  not on `horizontalSizeClass` — consistent with the anti-goal on device
  detection. Sidebar at ≥ 600 pt.
- Below 900 pt of window width (the unfolded Duo in portrait, ~669 pt),
  the `NavigationSplitView` starts with the sidebar **collapsed**
  (`columnVisibility = .detailOnly`), opened by the toolbar button and
  closed again on selection, so the detail column gets the full width.
  At ≥ 900 pt (the unfolded Duo in landscape, ~951 pt; iPad) the sidebar
  stays visible and, on the Duo, the detail column (~630 pt) is still wide.
  *Correction (Task 8):* 900 is not the smallest width that keeps the
  detail ≥ 600 pt. At exactly 900 pt the detail beside a ~320 pt sidebar is
  ~580 pt, so windows between 900 and ~920 pt get the narrow screen
  layouts in the detail. No iPhone has such a width today (the Duo is
  951 pt, the iPhone 18 Pro in landscape 874 pt with the sidebar
  collapsed); the threshold was kept.
  Related: inside Séances on a wide window the detail pane sits beside the
  260 pt list, so on the iPhone in landscape (874 pt minus the landscape
  safe-area insets) the workout detail pane is below 600 pt; it is always
  laid out narrow (`isWideLayout` forced to `false` on the pane), whatever
  the window width.
- iOS side columns (Home "Aujourd'hui", Séances list) are 260 pt instead of
  the Mac's 300 pt, so that hero + side column fit in ~620 pt of content.
- Séances on wide screens is an in-screen master–detail (HStack), not a
  third split column; the selection lives in the screen's state and is
  shown pushed when folded.

Keep the existing structure, restyled:

- Narrow: `TabView` with five tabs (Accueil, Activité, Sommeil,
  Entraînement, Corps); Séances reached from Entraînement, Tendances and
  Corrélations from Accueil. Unchanged.
- Wide: `NavigationSplitView` with the three sidebar groups that already
  match the Mac (Aujourd'hui, Entraînement, Analyse). The sidebar footer
  shows the Mac sync freshness ("Mac · il y a 2 h", or "Non appairé"),
  mirroring the Mac's sidebar footer.
- Every screen header: small uppercase eyebrow with the date
  (`HCFormat.longDate`), then the screen's verdict. Large navigation titles
  are replaced by this header on wide screens; on narrow screens the
  inline navigation title stays for back navigation.
- Pull-to-refresh on every screen reloads that screen's view model
  (current behaviour kept where it exists, added where it doesn't).

## Screens

Each screen: the narrow layout is one column in the order verdict →
contributors → history; the wide layout follows the Mac screen's
arrangement. Sketches show the content, not exact sizes.

### Accueil (`CompanionAdvisorView`)

Narrow:
```
SAMEDI 30 NOVEMBRE · Mac il y a 2 h
┃ Vous êtes en forme — bon moment pour une séance clé.
┌ FORME DU JOUR ─────────────┐
│ ring (medium) + 4 contributor rows, missing components │
└────────────────────────────┘
AUJOURD'HUI — 5 compact tiles with 7-day sparklines
CETTE SEMAINE — tiles with deltas vs same elapsed part of last week
OBSERVATIONS — compact rows
VO₂MAX — trend tile
[Tendances ›] [Corrélations ›]
```
Wide: the Mac Home — headline across, then the readiness hero (large ring +
contributors) beside the "Aujourd'hui" column (300 pt), then Observations and
Cette semaine full width.

Readiness-in-progress, store-unavailable and empty states keep their current
messages, rendered with `ProgressRing`, `InlineAlert` and `EmptyState`.

**Additive data change**: `CompanionHomeSnapshot` gains
`recentDays: [DaySummary]` (seven days, oldest first), computed in
`CompanionAdvisorViewModel.defaultCompute` with the existing shared
`PeriodSummaryEngine.lastDays(count:…)`, exactly as
`DashboardViewModel` does on the Mac. A test written first and seen failing
asserts the Home view model publishes seven days oldest first.

### Activité (`CompanionActivityView`)
Hero: medium ring + `ZoneBars` + kcal / exercise line. History: 14-day
chart coloured by intensity, touch readout. Wide: hero and history side by
side.

### Sommeil (`CompanionSleepView`)
Eyebrow with the night's date; hero: medium ring + `PhaseBar` of the last
night + four small stats (durée, profond, REM, réveils — "REM" kept, as on the Mac, rather than "paradoxal"). History:
14-night stacked chart with touch readout; averages as tiles. Wide: hero
beside the averages, chart full width.

### Entraînement (`CompanionTrainingView`)
Hero: race name + J−N display + plan state, or the "no plan received yet"
state with its current message. Then this week's sessions as inset rows with
done state, charge and VO₂max tiles, upcoming weeks as disclosure rows, and
"Voir mes séances ›". Wide: hero across, this week's sessions beside charge
and VO₂max (Mac `LoadAndVO2Section` arrangement). The plan stays read-only on
the iPhone (it is created on the Mac).

### Séances (`CompanionWorkoutsView`)
Narrow: this-week tiles, 12-week volume chart, list grouped by week; tapping
a workout pushes its detail (map if a route exists, stat grid). Wide:
master–detail like the Mac — list on the left (260 pt on iOS, the Mac keeps 300 pt), detail on the right;
with nothing selected the right side shows the overview (tiles + volume
chart). Selection survives a fold/unfold (folded, the selected workout is
shown pushed).

### Tendances (`CompanionTrendsView`)
Period picker in the header; chart cards with touch readout and the
min / mean / max strip (`SeriesStatsStrip`). Narrow: one column. Wide:
two-column grid.

### Corrélations (`CompanionCorrelationsView`)
Intro note (current wording); one card per pair with `r` and its strength
meter. Narrow: one column. Wide: two-column grid.

### Corps (`CompanionBodyView`)
Hero: weight display + 30-day delta + trend verdict; composition `PhaseBar`
when body fat exists; weight chart with touch readout; goal trajectory when
present. Data stays read locally from Santé (never pushed). The Mac-only parts
(Withings composition, Sankey) are not added. Wide: hero beside the tiles,
chart full width.

### Réglages (`CompanionSyncView`)
Kept as a sheet. Restyle only: eyebrow sections, status shown with
`StatusPill` (appairé / non appairé / dernière synchro), the same actions and
confirmation dialogs.

## Error handling and empty states

Every current empty, loading and error state is kept with its current
message, rendered through `EmptyState` / `InlineAlert`. No new error paths.

## Testing and verification

- Both schemes build without warnings; macOS tests (363) and iOS tests (123
  plus new ones) stay green.
- New unit tests, each seen failing first: the Home snapshot's
  `recentDays`; the shared nearest-point function of the chart readout.
- Mac snapshots before/after the design-system move are identical.
- iOS visual check by simulator screenshots (`xcrun simctl io <device>
  screenshot`) of every screen on **iPhone 18 Pro**, and on **iPhone Duo
  folded, unfolded portrait and unfolded landscape**, plus the iPhone 18 Pro
  and the folded Duo in landscape, in light and dark appearance, with
  realistic data. Both landscape directions are checked to rotate (one set
  of landscape screenshots per device suffices).
  Builder's call: how to fold/unfold the Duo simulator, and how to give the
  simulator realistic data (e.g. a DEBUG-only launch option that seeds the
  local store from a fixture database) — neither may ship in Release.
  *As built:* DEBUG-only environment hooks, read at launch (pass them with
  `SIMCTL_CHILD_` in front to `xcrun simctl launch`):
  `HC_FIXTURE_DB` (a SQLite file copied over the local store once, guarded
  by an `HC_FIXTURE_DONE` marker), `HC_FIXTURE_ROUTES` (a GPX folder copied
  over `routes/`), `HC_FIXTURE_SECTION` (a `CompanionSection` raw value
  opened before the first navigation render) and `HC_FIXTURE_WORKOUT=route`
  (selects the most recent workout with a GPS route). With the 1.7 GB
  fixture the app shows Accueil for about 25–35 s before the section
  applies; captures wait ~40 s. No fold or rotation command exists in
  `simctl`, and Simulator.app is not installed here, so only portrait and
  the folded Duo could be captured.
- The existing `CompanionSectionTests` (fold/unfold section mapping) stay
  green.

## Delivery order

1. Move the design system to `HealthCheckShared/Design/`, cross-platform
   colours and readout; Mac identical (snapshots) and green.
2. iOS shell (header, sidebar footer, screen background) + Accueil, with the
   `recentDays` addition.
3. The other screens: Activité, Sommeil, Entraînement, Séances, Tendances,
   Corrélations, Corps, then Réglages.
4. Screenshots on both devices, both appearances; README/ARCHITECTURE (EN and
   FR) updated; `CompanionScoreRingView` and other superseded views deleted.

Each step leaves both apps building and tested, so the work can stop
between steps without a broken `main`.

## Left to the builder

- Exact component APIs added for touch (e.g. inline variants of tiles that
  had tooltips) and whether `ChartCard` heights differ between narrow and
  wide.
- File split of the iOS screens (one file per screen plus sub-views, as on
  the Mac's `Views/Training/`).
- The fixture-data mechanism for simulator screenshots and the Duo fold
  procedure, within the constraint above.

# macOS UI Redesign — "Cockpit" Design

## Goal

Replace the minimal, uniform card stack of the macOS app with a deliberate,
native macOS 15 interface that reads like an athlete's cockpit: one verdict per
screen, big numbers with small labels, interactive charts, and a shared design
system so every section looks like the same product.

The analysis engines, view models and data pipeline are untouched except for
one additive series (seven daily summaries for sparklines). The iOS companion
is out of scope for this pass.

## Diagnosis of the current UI

- Every section is a vertical `ScrollView` of identical white cards, each
  introduced by the same `.title2.bold()` heading. Nothing has priority.
- Semantic colours and metric colours collide: green means both "good" and
  "exercise", red both "alert" and "calories".
- No typographic scale: ad-hoc `.system(size:)` calls per view.
- Charts are static: no hover, no value readout, fixed heights.
- The sync state (iPhone, Withings, last import) is only visible on the
  "Données" screen; nothing tells the user how fresh the numbers are.
- Workouts are a flat list; the GPS route only appears inline.
- `TrainingView.swift` is 1 267 lines with inline forms.
- Drop shadows on white cards look like a web template and vanish in dark
  mode.

## Design direction

**Native macOS cockpit.** Sidebar navigation kept, but the content area gains
a strict hierarchy:

1. **Verdict** — the one thing to read: a sentence or a number.
2. **Contributors** — why: components, zones, phases.
3. **History** — context: charts with hover readouts.

**Typography is the hierarchy.** Section titles become small uppercase
eyebrows; the large type is reserved for numbers and for one sentence per
screen. Numerals use the rounded design with monospaced digits everywhere.

**Colour discipline.** State colours (good / caution / alert) are reserved
for judgments: rings, progress bars, badges, alerts. Metric tints come from
`MetricStyle` and are used only to identify a metric (icon, line, bar), never
to judge it. One hero card per screen carries a faint tint gradient derived
from its state colour; everything else is a flat surface with a hairline.

**Signature.** The Home opens with the daily advice as a headline sentence
beside the readiness ring. Below it, every metric tile carries a seven-day
sparkline. That is the element the app is remembered by: it answers "how am
I today, and where am I coming from" in one glance.

## Design system (`HealthCheck/Views/Design/`)

- `Theme.swift`
  - `HCSpacing`: 4, 8, 12, 16, 20, 24, 32.
  - `HCRadius`: card 12, inner 8.
  - `HCType`: `display` (40 rounded bold), `metric` (28 rounded semibold),
    `metricSmall` (20 rounded semibold), `eyebrow` (caption, semibold,
    uppercase, tracking 0.8), `sectionTitle` (title3 semibold).
  - `HCState`: `.good`, `.caution`, `.alert`, `.neutral` with `color`, and
    `HCState(score:)` using the 70 / 50 thresholds already used by rings.
  - Surfaces: `hcCard()` modifier (control background fill, 0.5 pt
    separator border, no shadow), `hcHeroCard(tint:)` (same, plus a 6 %
    tint gradient).
- `Components/`
  - `SectionHeader(title:subtitle:trailing:)` — eyebrow title.
  - `StatTile(style:value:delta:sparkline:)` — icon, eyebrow label, metric
    value + unit, optional `DeltaBadge`, optional `Sparkline`.
  - `Sparkline(values:tint:)` — Swift Charts line, no axes, 7 points.
  - `ScoreRing(score:size:)` with `.large` (150), `.medium` (110),
    `.small` (56); `ProgressRing` for the readiness-in-progress case.
  - `ContributorRow(name:systemImage:score:detail:share:depth:)`.
  - `ZoneBars(minutes:colors:names:)`.
  - `PhaseBar(segments:)` — horizontal segmented bar (sleep phases, body
    composition).
  - `ChartCard` + `ScrubbableChart` — hover rule mark and value callout via
    `chartOverlay` + `onContinuousHover`.
  - `InlineAlert(severity:message:)`.
  - `EmptyState(title:message:systemImage:)`.
  - `StatusPill(text:state:)`.

## Navigation shell (`ContentView`)

- Sidebar groups: **Aujourd'hui** (Accueil, Sommeil, Effort),
  **Entraînement** (Plan, Séances), **Analyse** (Corps, Tendances,
  Corrélations), **Sources** (Données, with a status dot).
- Toolbar on every screen: a `StatusPill` giving the freshest sync ("iPhone ·
  il y a 2 h", "Withings · hier", "Import · 12 nov.") and a refresh button
  that reloads every view model.
- `Aller à` menu with ⌘1…⌘9 driven by a shared `NavigationModel`.
- Window minimum 1 000 × 680. Content is capped at 1 180 pt and centred.

## Screens

### Accueil
```
SAMEDI 29 NOVEMBRE                                 [status pill] [↻]
┃ Vous êtes en forme — bon moment pour une séance clé.      (headline, tier colour bar)
┌ FORME DU JOUR ──────────────────────────┐ ┌ AUJOURD'HUI ──────────┐
│ ring 150 + label │ 4 contributor rows   │ │ 5 compact stat tiles  │
│                  │ + missing components │ │ with sparklines       │
└─────────────────────────────────────────┘ └───────────────────────┘
OBSERVATIONS — one card, compact rows (icon, title, message)
CETTE SEMAINE — 5 stat tiles with deltas vs same elapsed portion last week
```
Sparklines need `DashboardViewModel.recentDays: [DaySummary]` (seven days,
oldest first) produced by a new `PeriodSummaryEngine.lastDays(count:...)`.

### Sommeil
Eyebrow with the night's date; hero card: medium ring + `PhaseBar` of the
last night + four small stats (durée, profond, REM, réveils); "14 nuits"
stacked chart with hover readout; averages as stat tiles.

### Effort
Hero: medium ring + `ZoneBars` + kcal / exercise line; 14-day history chart
coloured by intensity with hover readout.

### Séances
Master–detail inside the detail column: left list (300 pt) of workouts
grouped by week with compact rows; right pane shows the selected workout
(map if a route exists, stat grid) or, when nothing is selected, the
overview (this-week stat tiles + 12-week volume chart).

### Entraînement
Split into `Views/Training/`: `TrainingView` (composition), `GoalHero`,
`SeasonSection`, `PlanOverviewChart`, `WeekSessionsSection`,
`LoadAndVO2Section`, `WeekListSection`, `RaceGoalFormSheet`.
Hero: race name + J−N display + stats + maintenance / honesty notes; the
overview chart colours bars by week role; this week's sessions as rows with
done state; Charge and VO₂max side by side; upcoming and past weeks as
disclosure rows. The race form opens in a sheet.

### Corps
Hero: weight display + 30 d / 1 y deltas + `PhaseBar` composition + trend
verdict; stat tiles grid; Sankey and composition chart side by side; fat
share chart; goal card, creation in a sheet.

### Tendances
Period picker in the header; two-column grid of chart cards with hover
readout and a min / mean / max strip.

### Corrélations
Intro note; two-column grid; `r` shown with a strength meter.

### Données → "Sources"
Import drop zone as hero; one card listing the three sources (Apple Santé
export, Withings, iPhone) with status, last sync and actions.

## Error handling and empty states

Every screen keeps its current empty state, rendered through `EmptyState`
with a directive message. Alerts and confirmation dialogs are unchanged.

## Testing

- New unit test `PeriodSummaryEngineTests.test_lastDays_returnsOneSummaryPerDayOldestFirst`
  written first and seen failing before implementation.
- `xcodebuild test -scheme HealthCheck -destination 'platform=macOS'
  CODE_SIGNING_ALLOWED=NO` must stay green.
- The companion scheme must still build (shared view model changed).
- `#Preview` blocks on the main components with fixture data, rendered with
  Xcode previews for visual verification in light and dark appearance.

## Out of scope

iOS companion restyle, new analysis features, changes to thresholds or
formulas in `docs/METHODOLOGY.md`.

# Accessibility wave 1 — design (2026-12-01)

Wave 1 of the Apple HIG audit: make the iOS companion and the macOS app
exemplary on the four accessibility basics — Dynamic Type, contrast,
VoiceOver structure and Reduce Motion. Both apps share the design system in
`HealthCheckShared/Design/`; every fix goes there first so that all screens
benefit, and only then into individual screens.

Starting point: `docs/superpowers/a11y-baseline-2026-12.md` (XCUITest
`performAccessibilityAudit` on the iOS companion).

## Findings (verified in code on `main` 7888ad0)

### 1. Dynamic Type is ignored by figures and rings

- `HealthCheckShared/Design/Theme.swift:46-50` — `HCType.display`, `.metric`,
  `.metricSmall` are `Font.system(size: 40 / 26 / 19)`: fixed points, they
  never follow the text size setting. Used by `StatTile` and 11 screens.
- `HealthCheckShared/Design/Components/ScoreRing.swift:8-30` — ring diameter,
  line width and value fonts (`.system(size: 44 / 32 / 16)`, and 34 at
  `:108`) are fixed.
- `HealthCheckShared/Design/Theme.swift:286-295` — `IconBadge` has a fixed
  28-point frame and a fixed glyph size.
- `HealthCheckShared/Design/Components/Bars.swift:18,34` — `ZoneBars` labels
  live in fixed 50- and 54-point columns: they clip as soon as text grows.
- `@ScaledMetric` and `dynamicTypeSize` are used nowhere in the repository.
- Baseline audit: "Dynamic Type unsupported" on every metric number, "text
  clipped" on tracked eyebrows with `lineLimit(1)` (`StatTile.swift:27`,
  `ChartCard.swift` stats strip).

### 2. Contrast in light mode

Ratios computed with the WCAG 2.x formula, light mode, against the card fill
(white) and the grouped screen background (`#F2F2F7`):

| Token | Value | on white | on F2F2F7 | Needed |
|---|---|---|---|---|
| `HCColor.caution` (`Theme.swift:121`) | `#E08A14` | 2.69 | 2.41 | 4.5 (text) |
| `HCColor.brand` = `Color.teal` (`Theme.swift:125`) | system teal | ~2.2–2.6 | ~1.9–2.3 | 4.5 (text, tint of controls) |
| `HCColor.good` (`Theme.swift:120`) | `#29995F` | 3.61 | 3.23 | 4.5 |
| `HCColor.alert` (`Theme.swift:122`) | `#D13D42` | 4.70 | 4.21 | 4.5 |
| `.secondary` (secondaryLabel, 60 % alpha) | — | 3.44 | 3.08 | 4.5 |
| `.tertiary` (`ContributorRow.swift:25,39,65,73,86`) | — | ~2.0 | ~1.8 | 4.5 |

- State colours are used as **text** (verdicts in `HomeReadinessCard`, delta
  badges, warnings in `RaceGoalFormSheet`/`WeekSessionsSection`), and
  `brand` is used as text (`GoalHero.swift:94`, `WeekSessionsSection.swift:211`,
  `ContributorRow.swift:81`, `CompanionTrainingView.swift:199`) and as the
  `.tint()` of text-bearing controls.
- `ZoneBars` (`Bars.swift:17`) draws "Zone 3" in `.yellow` and "Zone 2" in
  `.teal` as text.
- `hcEyebrow()` (`Theme.swift:275-280`) is `.secondary`: every section
  eyebrow, tile title and unit "nearly passed" in the audit; the Séances rows
  failed outright.
- "Increase Contrast" (`colorSchemeContrast` / `accessibilityContrast`) is
  honoured nowhere.
- Dark mode is fine (all state colours above 6:1 on `#1C1C1E`).

### 3. VoiceOver

- No element carries the `.isHeader` trait: the rotor's heading navigation
  finds nothing. `SectionHeader` and `ScreenHeader`
  (`SectionHeader.swift:19,45`) are the section titles of every screen.
- `ScoreRing` (`ScoreRing.swift:73`) reads "Score 60 sur 100" — it never says
  which score (forme, sommeil, activité).
- Charts (8 Swift Charts screens + `ChartCard`) have no label, no summary and
  no audio graph; VoiceOver walks every mark. On Corrélations, the audit
  itself times out on the scatter plots.

### 4. Reduce Motion

- `ScoreRing` and `ProgressRing` (`ScoreRing.swift:74-79,118-123`) animate
  their fill on appear and on change, whatever the setting.
- macOS: `withAnimation(.snappy)` expansions (`GoalHero.swift:141`,
  `WeekSessionsSection.swift:229`, `WeekListSection.swift:46,174`) and
  `.animation(.easeInOut)` in `ImportView.swift:89` ignore the setting.

## Approach

### 1. Dynamic Type

- `HCType.display / .metric / .metricSmall` become **relative text styles on
  iOS** (`.largeTitle` bold rounded, `.title` semibold rounded, `.title3`
  semibold rounded — 34 / 28 / 20 points at the default size, close to the
  former 40 / 26 / 19) and keep their fixed sizes on macOS, where text styles
  are much smaller and the system has no Dynamic Type for third-party apps.
- `ScoreRing` / `ProgressRing`: one `@ScaledMetric` factor scales diameter,
  line width and value font together; the factor is capped (pure function
  `HCDynamicType.ringScale`) so a ring never outgrows a phone width.
- `IconBadge`: `@ScaledMetric` size.
- Reflow at accessibility sizes (`dynamicTypeSize.isAccessibilitySize`):
  `ZoneBars` drops its fixed columns, eyebrows lose `lineLimit(1)` on iOS,
  rows that put a label and a value side by side stack them. Screens are
  adjusted after looking at AX-XL screenshots, not pre-emptively.
- No global `.dynamicTypeSize(...)` cap: only the ring is bounded.

### 2. Contrast

- `HCColor` gets **four variants per token**: light, dark, light + increased
  contrast, dark + increased contrast. iOS resolves them in a `UIColor`
  dynamic provider (`traits.accessibilityContrast == .high`); macOS in an
  `NSColor(name:)` provider matching the four `NSAppearance` names
  (`.accessibilityHighContrastAqua`, `.accessibilityHighContrastDarkAqua`).
  Increase Contrast is therefore honoured by every view that uses a token,
  with no `@Environment` read in the views.
- New light values (identity kept: same hues, darker):
  `good #1E7A4C`, `caution #A15C00`, `alert #B5262B`, `brand #00727E`.
  Dark values unchanged except `brand` (a fixed teal instead of the system
  one, so it can be tested).
- `brand` is used as text and as control tint: it is darkened in light mode
  rather than split into `brand` / `brandText`.
- New text tokens `HCColor.secondaryText` (light `#6C6C72`, replaces
  `.secondary` where the background is a card or the screen) and
  `HCColor.tertiaryText` (replaces `.tertiary` in `ContributorRow`).
  `hcEyebrow()` uses `secondaryText`.
- **Selectable list rows keep `.secondary`**: in `List(selection:)` (Mac
  sidebar, Mac `WorkoutList`, iOS sidebar) the hierarchical style follows the
  selection highlight; a concrete colour would turn grey on blue. No blanket
  sed of `.secondary`.
- `ZoneBars`: labels in the primary colour, the zone colour moves to a dot
  and to the bar (graphics, 3:1 not required for identification — the label
  carries the meaning).
- Metric tints (`MetricStyle.tint`: orange, mint, cyan, yellow…) identify,
  they never carry meaning alone (an eyebrow always names the metric); they
  stay as they are in this wave.
- Pure `HCContrast` (WCAG relative luminance, ratio, alpha compositing) in
  `HealthCheckShared/Design/`, unit-tested on both platforms; token tests
  check every text token at 4.5:1 and graphic use at 3:1 against the card
  fill, the screen background, the inset fill composited over the card, and
  the hero gradient (tint at 14 % over the card), in light, dark and both
  increased-contrast variants.

### 3. VoiceOver

- `.accessibilityAddTraits(.isHeader)` on `SectionHeader` and `ScreenHeader`
  titles (hence on `ChartCard` and `CompanionScreenHeader`) — **not** in
  `hcEyebrow()`, which also styles tile titles and "Min / Moyenne / Max".
- `ScoreRing(score:label:)` and `ProgressRing(fraction:label:)` take a
  required metric name; the spoken text comes from a pure, tested
  `ScoreRing.accessibilityText(label:score:)` ("Forme du jour, 60 sur 100").
- Charts: a pure `ChartSummary` (fixed locale, calendar, never `Date()`)
  builds the spoken summary of a dated series (period, minimum, maximum,
  latest value, trend). `chartReadout` — already applied to every dated
  series — adds the summary as `accessibilityValue` and an
  `accessibilityChartDescriptor` (audio graph). Charts without readout get a
  label and a summary written for them.
- `ChartCard` passes its title as the chart's accessibility label.

### 4. Reduce Motion

- Pure `HCMotion.animation(_:reduceMotion:) -> Animation?` returns `nil`
  when Reduce Motion is on; every `withAnimation` / `.animation` call site
  goes through it with `@Environment(\.accessibilityReduceMotion)`.
- Rings draw directly at their value when Reduce Motion is on
  (`progress = isStatic || reduceMotion ? target : animated`).

### Tests

- Unit: `HCContrast` (known pairs, alpha compositing), token contrast on iOS
  and macOS, `ringScale`, `ScoreRing.accessibilityText`, `ChartSummary`,
  `HCMotion.animation`. Each regression test is seen failing — against the old
  token values, or by mutating the code — before it is accepted.
- UI: `AccessibilityAuditUITests` gains a standalone Accueil audit that waits
  for a screen-header identifier instead of the date-dependent "Forme du
  jour"; the baseline doc records before/after counts per screen.
- Visual: screenshots at default size, AX-XL, light + Increase Contrast, and
  dark.

## Non-goals (later waves)

Onboarding, wording, SF Symbols and icons, haptics, widgets, VoiceOver
listened to by ear on every screen, landscape at accessibility sizes, the
MapKit legal link hit region (system-provided), metric tint palette.

## Outcome (2026-12-02)

What shipped differs from the approach above on these points:

- **Token values.** Measuring the hero card (tint at 14 % over the card)
  and the inset block pushed the light values darker than first planned:
  `good #1A6E43`, `caution #925300`, `alert #B5262B`, `brand #006B76`,
  `secondaryText #606066`; increased-contrast and dark values are in
  `HCColor` (`Theme.swift`). Each token is an `HCColor.Token` with four
  values and an `HCColor.Variant` chooser.
- **No `tertiaryText`.** A tertiary grey cannot reach 4.5:1 on the hero card
  and still differ visibly from the secondary one; `.tertiary` uses became
  `secondaryText`.
- **Zone colours are tokens** (`HCColor.zones`, 3:1 on the card in all four
  appearances), not only a label colour change.
- **Ring text** reads "Score de sommeil : 60 sur 100" and
  "Forme du jour : score en préparation, 35 % des données réunies".
- **Charts.** `chartReadout` makes the chart a labelled container (title +
  `ChartSummary` value) whose marks keep their own labels, plus the audio
  graph. `ChartCard` itself adds no label (it would have relabelled a
  non-chart content such as an empty-state text). Mac charts without a
  readout (training plan overview, workouts volume) rely on their card
  header for now — later wave.
- **Zone rows** stay separate VoiceOver elements: combined, the audit
  reported them as hit areas too small.
- **Mac Increase Contrast** is wired (`bestMatch` over the high-contrast
  appearance names) and unit-tested on the value side, but not yet seen at
  runtime: a test cannot build a high-contrast `NSAppearance`.

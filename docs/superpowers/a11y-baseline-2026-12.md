# Accessibility audit baseline — iOS companion (2026-12)

Starting point for a later accessibility wave. Collected by
`AccessibilityAuditUITests` (`CompanionUITests/`), which runs
`XCUIApplication.performAccessibilityAudit(for: .all)` once per main screen
and **never fails the suite**: every issue is recorded and attached to the
`.xcresult` as `a11y-audit-<screen>`.

- Device: HC iPhone 18 Pro simulator (iOS 27.2), portrait, light appearance,
  default text size, the 1.7 GB fixture, locale `fr_FR`.
- Audit types: contrast, element detection, hit region, sufficient element
  description, Dynamic Type, text clipped, trait.
- Not covered: VoiceOver listened to by ear, larger accessibility text
  sizes actually applied, dark appearance, landscape.

## Per screen

| Screen | Issues | Notes |
|---|---|---|
| Tendances | 19 | 15 contrast "nearly passed", 2 text clipped, 2 Dynamic Type unsupported |
| Séances | 19 | 4 contrast **failed** (workout rows), 9 contrast nearly passed, 3 clipped, 3 Dynamic Type |
| Séance (detail) | 26 | 9 contrast nearly passed, 5 clipped, 8 Dynamic Type (4 unsupported, 4 partially), 3 element detection, 1 hit region |
| Corrélations | — | **Audit did not complete** ("Audit failed to complete in time"), twice |
| Accueil, Activité, Sommeil, Entraînement, Corps | — | See "Not yet collected" below |

## Findings, grouped

1. **Contrast failed on Séances rows.** The secondary texts of the workout
   list (`SEMAINE DU 5 OCT.`, `lundi 06:05`, `Autre`, `10 min`) fail the
   contrast check. They use `.secondary` on the card fill.
2. **Contrast "nearly passed" everywhere on eyebrows and units.** Section
   eyebrows (`SÉRIES`, `FC REPOS`, `CETTE SEMAINE`, `DÉTAIL`…), the date
   eyebrow of `CompanionScreenHeader`, subtitles and units (`bpm`, `kg`,
   `km`, `kcal`, `/km`). All are `.secondary` / `hcEyebrow()` styles: one
   token change in `HealthCheckShared/Design` would move all of them.
3. **Text clipped on eyebrows.** The uppercase, tracked eyebrows
   (`MARDI 1 DÉCEMBRE`, `FC REPOS`, `VOLUME HEBDOMADAIRE`, `CETTE SEMAINE`,
   `DURÉE`, `DISTANCE`, `ALLURE`, `CALORIES`) are reported clipped. Likely
   the tracking plus `lineLimit(1)` in `hcEyebrow()`; check at larger text
   sizes.
4. **Dynamic Type unsupported on metric numbers.** Large figures (`73`,
   `87,8`, `55 min`, `5,1`, `368`, `10:40`, the `0` tiles on Séances) use
   fixed-size fonts (`HCType.metricSmall` and the `StatTile` value font);
   units are "partially unsupported". Switching them to a relative text
   style with `relativeTo:` would fix the whole family.
5. **Hit region too small:** the MapKit "Mentions légales" link on the
   workout map (system-provided; probably leave as is).
6. **Element detection: "Potentially inaccessible text"** (3) on the
   workout detail, no element attached; likely text drawn inside the map or
   chart. Needs a manual VoiceOver pass.
7. **Corrélations audit times out.** The scatter plots expose many chart
   elements; the audit cannot finish. That is itself a signal that the
   screen is heavy for assistive technologies.

## Not yet collected

The audit of Accueil, Activité, Sommeil, Entraînement and Corps runs in
`testAuditTodayScreens` after Corrélations. In the runs of 2026-12-01 it did
not reach them: the Corrélations audit timed out, then the host machine ran
out of memory (another build was swapping ~89 GB), and the simulator stopped
answering. Re-run `AccessibilityAuditUITests` on a quiet machine to fill
these rows.

## Wave 1 — before / after (2026-12-02)

Same device, fixture, light appearance and default text size. "Before" is
the tree just before the wave (commit `c05d6a0`, harness only: one test per
screen, waits on `screen.header.<section>`); "after" is the end of the wave.
Raw reports: `docs/superpowers/a11y-audit/before/` and `.../after/`.

| Screen | Before | After | Before → after, by type |
|---|---|---|---|
| Accueil | 25 | 13 | contrast failed 15 → 10, nearly 6 → 0, Dynamic Type 4 → 3 |
| Activité | 20 | 4 | contrast failed 11 → 2, nearly 6 → 0, Dynamic Type 1 → 1, clipped 2 → 1 |
| Sommeil | 33 | 22 | contrast failed 7 → 3, nearly 8 → 0, Dynamic Type 17 → 17, clipped 1 → 1, element detection 0 → 1 |
| Entraînement | 13 | 2 | contrast nearly 8 → 1, Dynamic Type 2 → 0, clipped 3 → 1 |
| Corps | 28 | 8 | contrast failed 7 → 4, nearly 12 → 0, Dynamic Type 8 → 4, clipped 1 → 0 |
| Séances | 19 | 4 | contrast failed 4 → 3, nearly 9 → 0, Dynamic Type 3 → 0, clipped 3 → 1 |
| Séance (detail) | 26 ¹ | 10 | contrast nearly 9 → 0, Dynamic Type 8 → 6, clipped 5 → 3, element detection 3 → 0, hit region 1 → 1 |
| Tendances | 19 | 3 | contrast nearly 15 → 0, Dynamic Type 2 → 0, clipped 2 → 3 |
| Corrélations | 20 | 6 | contrast nearly 11 → 0, Dynamic Type 8 → 6, clipped 1 → 0 |
| **Total** | **203** | **72** | |

¹ The "before" run of the workout detail timed out on a UI query (184 s);
26 is the count of the first baseline run above.

A second full run on the final tree (after the chart container labels,
`11ebae7` + chart fix) gave 83 issues: Séances 12, Sommeil 28, Tendances 0,
the other screens identical. The audit varies from run to run with what is
on screen when it fires (scroll position, chart loading); read the counts
as ±10.

The Corrélations audit now completes in 54 s (190 s before; it timed out
twice in the first baseline): the scatter plots read as one element each.

### What remains, and why

- **"Contrast failed" on small text inside hero cards** (Accueil 10, Corps 4,
  Sommeil 3, Activité 2). Measured on the audit screenshot itself, those
  texts render `#606066` (secondary) or `#006B76` (brand) on
  `#E2EFF0`–`#ECF4F5`: 5.3:1 to 5.6:1, above 4.5:1, and the token tests
  check the same surfaces. Unresolved disagreement between the audit and the
  pixels; one hypothesis is the audit's sampling of thin caption glyphs over
  a gradient. To decide with Vincent.
- **Séances "contrast failed" (3)**: `Autre`, `lundi 06:05`, `10 min` are the
  rows drawn under the translucent tab bar at the bottom of the screen (see
  the audit screenshot): most likely the overlay, not the row colours; not
  re-audited scrolled up.
- **Dynamic Type "partially unsupported"** (Sommeil 17 → 17, workout
  detail 6, Corrélations 6, Corps 4): mostly the PhaseBar legends, the sleep
  fact grid, the workout-detail tiles and the strength-meter labels, plus the
  ring figure (capped at 1.5× by design: "unsupported" on `60`). Cause not
  established for the others; candidates are the `.fixedSize()` legend row
  and `minimumScaleFactor`. The screens were checked at
  accessibility-extra-large: text grows and reflows.
- **Text clipped**: tracked uppercase eyebrows still reported on a few
  headers; none looked cut on the default-size and AX-XL screenshots of the
  main screens.
- **Hit region**: the MapKit "Mentions légales" link (system).

## How to re-run

```bash
TEST_RUNNER_HC_FIXTURE_DB=<copy of health.sqlite> \
TEST_RUNNER_HC_FIXTURE_ROUTES=<copy of routes/> \
xcodebuild test -scheme HealthCheckCompanionUITests \
    -destination 'platform=iOS Simulator,name=<simulator>' \
    -collect-test-diagnostics never \
    -only-testing:HealthCheckCompanionUITests/AccessibilityAuditUITests \
    -resultBundlePath audit.xcresult
xcrun xcresulttool export attachments --path audit.xcresult --output-path audit-out
```

Each `a11y-audit-<screen>` attachment is tab-separated: audit type, compact
description, element type, element label, element identifier.

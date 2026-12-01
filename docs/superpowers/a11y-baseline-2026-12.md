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

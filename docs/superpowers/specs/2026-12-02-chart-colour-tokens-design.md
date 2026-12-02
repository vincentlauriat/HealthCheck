# Chart colour tokens (HIG wave 3, part 1) — short design

Date: 2026-12-02. Approved by Vincent (« oui pour 1 »).

## Intent

Wave 2 gave every metric tint four variants (light, dark, and both with
Increase Contrast) and a 3:1 floor. A few chart colours were left on system
or hard-coded values: they can fall below 3:1 in light mode, ignore
Increase Contrast, and (sleep « Profond ») vanish on dark backgrounds.
Finish the job so every identity colour in a chart is a tested token.

## Scope

| Where | Today | Becomes |
|---|---|---|
| Sleep phases (`SleepPhaseStyle`, `Bars` preview) | hand-made RGB, `.purple`; dark variant on iOS only | `HCColor.Sleep.deep / rem / core` |
| Plan phases (`PlanOverviewChart`) | `.indigo` (peak), `.mint` (taper) | `HCColor.Metric.indigo`, `HCColor.Metric.mint` |
| Weight Sankey « autres » | `.teal` | `HCColor.Metric.teal` |
| Correlation strength ≥ 0.6 (Mac, iPhone) | `.purple` | `HCColor.Metric.purple`; 0.4–0.6 `.blue` → `HCColor.Metric.blue` |

`StoreErrorView`'s `.orange` icon is a state, not a chart: it becomes `HCColor.caution`.

## Rules

- Hues unchanged: deep stays a dark indigo, REM a violet, light sleep a
  light blue. Only lightness moves.
- Each new token: ≥ 3:1 on card, screen, inset, Mac window, in all four
  appearances — added to the existing contrast tests (iOS and Mac).
- New for sleep: the three phases sit side by side in a stacked bar, so they
  must also tell apart from each other — a test asserts a minimum colour
  distance (CIELAB ΔE ≥ 20) between each pair, in each appearance.

## Approaches

Only one sensible way: the token pattern wave 2 established (`Token` with
four variants, listed in an `all` collection the tests iterate). Keeping
system colours fails the contrast floor; a separate palette type would
duplicate `Token`.

## Left to the builder

Exact hex values, chosen to pass the tests while staying close to today's hues.

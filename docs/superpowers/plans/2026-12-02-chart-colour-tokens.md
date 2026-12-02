# Chart colour tokens Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** every identity colour in a chart is a four-variant `Token` that the contrast tests check.

**Architecture:** add `HCColor.Sleep` (three tokens + `all`) next to `HCColor.Metric` in `Theme.swift`; point `SleepPhaseStyle`, `PlanOverviewChart`, `WeightSankeyView`, both correlation strength meters and `StoreErrorView` at tokens.

**Tech Stack:** SwiftUI, XCTest; XcodeGen project.

**Spec:** `docs/superpowers/specs/2026-12-02-chart-colour-tokens-design.md`

## Global Constraints

- Tokens: ≥ 3:1 on card, screen, inset, Mac window, in light / dark / light+high / dark+high.
- Sleep phases pairwise CIELAB ΔE ≥ 20 in each appearance.
- Hues kept: deep = dark indigo, REM = violet, core = light blue.
- iOS tests without `CODE_SIGNING_ALLOWED=NO`; macOS tests with it. Each new test seen failing by mutation.

## Review Focus

- Deep sleep on a dark background (today's iOS-only dark variant must not regress; Mac now gets one too).
- REM vs deep under Increase Contrast: darkening both can bring them together — covered by the ΔE test over all four variants.
- Correlation meter: 0.4–0.6 blue and ≥ 0.6 purple must stay distinct from brand teal (0.2–0.4).

---

### Task 1: Sleep tokens

**Files:** Modify `HealthCheckShared/Design/Theme.swift`, `HealthCheckShared/Design/SleepPhaseStyle.swift`, `HealthCheckShared/Design/Components/Bars.swift:163-165`; Test `CompanionTests/ContrastTokensIOSTests.swift`, `HealthCheckTests/ContrastTokensMacTests.swift`.

**Produces:** `HCColor.Sleep.deepValues/remValues/coreValues: Token`, `.deep/.rem/.core: Color`, `static let all: [(name: String, token: Token)]`.

- [ ] Tests: `test_sleepTokens_reachGraphicContrast_inEveryAppearance` (iOS) and `test_sleepTokens_reachGraphicContrast_inEveryAppearance` (Mac), same loop as the metric-token test over `HCColor.Sleep.all`; `test_sleepPhases_stayApartFromEachOther` asserting ΔE76 ≥ 20 for each pair and each `HCColor.Variant` (Lab conversion as a test helper).
- [ ] Run: fails to compile (no `HCColor.Sleep`).
- [ ] Add tokens; `SleepPhaseStyle.deepColor/remColor/coreColor` = `HCColor.Sleep.*` (drop the `#if os` branch); `Bars` preview uses `SleepPhaseStyle`.
- [ ] Run both suites: pass. Mutate one light value to a pale one → contrast test fails; restore.
- [ ] Commit `feat(design): sleep phase colour tokens`.

### Task 2: Remaining chart colours

**Files:** Modify `HealthCheck/Views/Training/PlanOverviewChart.swift:21-22`, `HealthCheck/Views/WeightSankeyView.swift:16`, `HealthCheck/Views/CorrelationsView.swift:92-93`, `Companion/Views/CompanionCorrelationsView.swift:168-169`, `HealthCheck/Views/StoreErrorView.swift:21`.

- [ ] peak → `HCColor.Metric.indigo`, taper → `HCColor.Metric.mint`, Sankey « autres » → `HCColor.Metric.teal`, strength ≥ 0.6 → `HCColor.Metric.purple`, 0.4–0.6 → `HCColor.Metric.blue`, store error icon → `HCColor.caution`. These tokens are already contrast-tested.
- [ ] Verify no system chart colour is left: `grep -rnE '\.(purple|indigo|mint|teal|orange|cyan|pink|yellow)\b' HealthCheck Companion HealthCheckShared --include='*.swift' | grep -v 'HCColor\|Metric\.'` returns nothing.
- [ ] Build macOS, iOS tests, screenshot Sleep (iPhone light + dark).
- [ ] Commit `refactor(design): chart colours use tested tokens`.

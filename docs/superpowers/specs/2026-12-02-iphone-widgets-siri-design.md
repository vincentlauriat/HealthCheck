# iPhone widgets and Siri — design (HIG wave 3, part 3)

## Intent
See today's form, last night and the weight trend without opening the app — at wake-up, on the
Home and Lock Screens, or by asking Siri. Sync to the Mac from the widget. iPhone and iPhone Duo
only; the Mac (widgets) comes in a later PR if these are liked; iPad and Watch are set aside
(Vincent, 2026-12-02).

## Goals
- Home Screen widgets, read-only:
  - small « Forme » — readiness score /100 in its state colour, one-word state, date;
  - small « Nuit » — duration, sleep score, deep/REM/core bar;
  - medium « Aujourd'hui » — form, night, weight with trend, « Synchroniser » button, last sync.
- Lock Screen: circular gauge (readiness), rectangular (form + night).
- Tapping a widget opens its section (Accueil, Sommeil, Corps).
- Three App Shortcuts answered by Siri without opening the app: « Quel est mon score de forme
  dans HealthCheck ? », « Comment était ma nuit dans HealthCheck ? », « Où en est mon poids dans
  HealthCheck ? ». Usable in the Shortcuts app and automations.
- « Synchroniser » button: runs the same `syncNow()` as the app.

## Non-goals / anti-goals
- No HealthKit writes; no new permission.
- No configurable widgets, no Live Activity, no Control Center control (later, if wanted).
- A widget never shows a number older than it says: a stale value shows its date, never « aujourd'hui ».

## Approaches
1. **Snapshot file (chosen).** After each refresh, the app writes a small JSON
   (`WidgetSnapshot`: readiness, state, night, weight + trend sentence, last sync, generated-at) into
   the App Group container and calls `WidgetCenter.reloadAllTimelines()`. Widgets and Siri read it.
   Instant, tiny memory, no engine code in the extension.
2. Shared SQLite in the App Group, engines in the extension — the store is ~1.7 GB and a widget
   has ~30 MB of memory; would also need migrating the store. Rejected.
3. Widget asks the app over IPC — not available to widgets. Rejected.

## Decisions
- App Group `group.fr.vincentlauriat.healthcheck` on the app and a new `HealthCheckWidgets`
  extension (iOS 17). Snapshot written from `CompanionAdvisorViewModel.apply(_:)` and after a sync.
- Texts reuse the app's sentences (`BodyHeadline`, readiness state labels), vouvoiement, French.
- Colours: existing tokens (`HCState`, `HCColor.Sleep`); widget backgrounds via `containerBackground`.
- Sync button: an `AppIntent` that conforms to `LiveActivityIntent`, compiled into both targets,
  so that it runs in the app's process (Apple: such intents run in the app). Reports conflict on
  whether that holds once the app was quit: if it does not on a device, the button falls back to
  opening the app and syncing. Siri shortcuts read the snapshot (no sync, no HealthKit).
- Deep links: `healthcheck://section/<home|sleep|body>` handled by the root view.
- Refresh: widgets reload when the snapshot changes; timeline policy `.after(next midnight)` so the
  date label rolls over; at midnight a yesterday score shows « hier ».

## Left to the builder
Exact layouts within the sizes, the Siri answer sentences (short, one line), snapshot field names.

## Risks
- App Group needs provisioning on a device (Xcode automatic signing, Vincent's account); the
  simulator works without it.
- Sync-from-widget with the app quit can only be verified on a device paired with the Mac.

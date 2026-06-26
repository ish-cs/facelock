# FaceLock — Design

**Date:** 2026-06-25
**Status:** Approved design, pre-implementation
**Author:** Ishaan Pandey

## Summary

A macOS menu-bar app that runs 24/7, watches the built-in camera, and **locks the screen when an unauthorized person is at the Mac while the owner is not.** Owner's face is enrolled locally. Everything runs on-device — no frames, embeddings, or telemetry ever leave the machine.

## Goals

- Always-on background protection that locks the screen on the "stranger present, owner absent" condition.
- 100% on-device face recognition. No network code.
- Low battery / CPU footprint (it runs all day).
- Configurable trigger rules and grace period.
- Survives sleep/wake and relaunches at login.

## Non-Goals (YAGNI)

- No cloud sync, accounts, or multi-device support.
- No logging of who was seen / face history / snapshots saved to disk.
- No mobile app.
- No multi-user enrollment beyond the single owner (can add later; not v1).

## Architecture

Native Swift app (SwiftUI + AppKit), `LSUIElement` menu-bar agent. Four isolated units, each with one purpose and a well-defined interface.

```
┌─────────────────────────────────────────────────┐
│  Menu Bar App (SwiftUI + AppKit, LSUIElement)    │
│  status icon · enroll · settings · pause         │
└───────────────┬─────────────────────────────────┘
                │
   ┌────────────┼─────────────┬──────────────────┐
   ▼            ▼             ▼                  ▼
CameraEngine  FaceMatcher   PolicyEngine      Locker
(AVFoundation (Vision +     (state machine +  (lock the
 frame feed)   embeddings)   grace timer)      screen)
```

| Unit | Responsibility | Interface (in → out) | Depends on |
|------|---------------|----------------------|------------|
| **CameraEngine** | Pull camera frames at low FPS (~3–5 fps) to save battery; emit pixel buffers | `start()/stop()` → stream of `CVPixelBuffer` | AVFoundation |
| **FaceMatcher** | Detect faces (Vision), compute an embedding per face, classify each as `me` / `unknown` against the enrolled profile | `classify(buffer)` → `FrameResult { ownerPresent: Bool, unknownCount: Int }` | Vision |
| **PolicyEngine** | Hold the rules + grace timer; turn per-frame classifications into a lock decision | `ingest(FrameResult)` → `LockDecision` | — (pure logic, fully testable) |
| **Locker** | Lock the screen | `lock()` | private login API |

Each unit is independently testable. PolicyEngine is pure logic with no system dependencies — the core decision logic gets unit tests with synthetic frame sequences.

## Data Flow

1. CameraEngine emits a frame (~3–5 fps).
2. FaceMatcher detects all faces, embeds each, classifies → `FrameResult { ownerPresent, unknownCount }`.
3. PolicyEngine feeds the result into its state machine + grace timer.
4. When the active rule's condition holds continuously for the grace period, PolicyEngine emits `LockDecision.lock`.
5. Locker locks the screen. App returns to monitoring; no further action until next session.

## Enrollment

- **First run:** capture ~10–15 frames of the owner's face from slight angles; store embeddings only (not images) locally in Application Support, file-protected.
- **Settings:** "Re-enroll" and "Add another angle."
- No cloud. No raw images persisted after embedding.

## Lock Policy

Per-frame classification feeds a rule set. **Default = Strict.** All rules are toggleable in settings.

| Rule | Condition | Default |
|------|-----------|---------|
| **Strict** | Owner face absent **AND** ≥1 unknown face present | ☑ on |
| **Stranger-always** | ≥1 unknown face present (even if owner also present) — shoulder-surfer protection | ☐ off |
| **Walk-away** | Owner absent for N seconds, nobody present | ☐ off |

Additional settings:
- **Grace period slider** (0–10s, **default 4s**) — the condition must hold *continuously* for this duration before locking, to absorb detection flicker (looking away, lighting changes).
- **Match sensitivity slider** — embedding-distance threshold for `me` vs `unknown`.
- **Pause** — temporarily disable monitoring from the menu bar.

## Locking Mechanism

macOS has no public "lock now" API. Two options:

- **(a) Recommended:** private `SACLockScreenImmediate` from `login.framework` — instant and reliable; the approach real lock apps use.
- **(b) Fallback:** `pmset displaysleepnow` + "require password immediately" — fully public, but leaves a small unlock window.

Ship with (a); keep (b) as a documented fallback if the private symbol is unavailable.

## Cross-Cutting Requirements

> ⚠️ **Two hard requirements that must be handled in the plan:**
> 1. **Camera permission** — TCC prompt on first run; app must degrade gracefully (clear status) if denied.
> 2. **Persistence** — must survive sleep/wake and relaunch at login via a LaunchAgent.

## Privacy

- Everything on-device. No frames or embeddings leave the Mac.
- No network code in the app at all.
- Only face *embeddings* are persisted, never raw images.

## Testing Strategy

- **PolicyEngine:** unit tests with synthetic `FrameResult` sequences covering each rule, grace-timer expiry, flicker absorption, and rule combinations.
- **FaceMatcher:** test classification against a small fixture set of embeddings (owner vs others); verify sensitivity threshold behavior.
- **CameraEngine / Locker:** thin system wrappers — manual + integration verification (permission flow, actual lock).
- **End-to-end:** manual verification of the full path (stranger appears → 4s → lock) and the persistence/login-relaunch behavior.

## Open Questions

- None blocking. Sensitivity default and exact embedding approach (Vision face-print vs a small bundled model) to be finalized during implementation planning.

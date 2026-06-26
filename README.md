# FaceLock

A macOS menu-bar app that runs 24/7, watches the camera, and **locks your screen when you're away and a stranger appears.** Your face is enrolled locally; everything runs on-device and no frames ever leave your Mac.

## How it works

```
CameraEngine ──frames(~4fps)──▶ FaceMatcher ──FrameResult──▶ PolicyEngine ──lock?──▶ Locker
 (AVFoundation)                 (Vision feature-prints)      (rules + grace timer)   (login.framework)
```

- **CameraEngine** — throttled camera feed (~4 fps to save battery).
- **FaceMatcher** — Vision detects each face, computes a feature-print, and classifies it owner vs stranger against your enrolled samples.
- **PolicyEngine** — pure, fully unit-tested rules + grace timer (the lock decision).
- **Locker** — `SACLockScreenImmediate` (private `login.framework`), with a `pmset` fallback.

## Build & run

Requires Xcode 16+ and [XcodeGen](https://github.com/yonyz/XcodeGen) (`brew install xcodegen`).

```sh
xcodegen generate              # generate FaceLock.xcodeproj
open FaceLock.xcodeproj         # then press Run in Xcode
# — or build + launch from the CLI —
xcodebuild build -scheme FaceLock -configuration Debug -derivedDataPath build
open build/Build/Products/Debug/FaceLock.app
```

The app has **no Dock icon** — look for its icon in the **menu bar** (top-right).

## First run

1. Click the menu-bar icon → **Grant Camera Access** (approve the macOS prompt).
2. Click **Enroll Your Face** → look at the camera, turn your head slightly; it captures 12 samples.
3. It switches to **Monitoring** automatically. Done.

## Lock rules (Settings)

| Rule | Locks when | Default |
|------|-----------|---------|
| **Strict** | you're absent **and** a stranger is present | on |
| **Stranger-always** | any stranger appears (even if you're here) | off |
| **Walk-away** | nobody present for the walk-away delay | off |

- **Grace period** (default 4s) — how long a stranger condition must hold before locking, to absorb detection flicker.
- **Match sensitivity** — auto-calibrated at enrollment from your own sample spread; the slider scales it. The menu shows the live `dist`/`thr` so you can tune it.
- **Launch at login** — via `SMAppService`.

## Privacy

100% on-device. Only Vision feature-prints are stored (in `~/Library/Application Support/FaceLock/`), never raw images. There is no network code.

## Tests

```sh
xcodebuild test -scheme FaceLock -destination 'platform=macOS' -only-testing:FaceLockTests
```

Pure-logic tests (PolicyEngine rules/grace timer, FaceClassifier thresholds) run headless — no app launch, no camera.

## Known limitations (v1)

- Recognition uses Vision's general image feature-print (Apple exposes no public face-embedding API). It's decent, not face-net-grade — if owner/stranger discrimination disappoints, the `FaceMatcher` is an isolated seam where a CoreML face model can be dropped in. Tune the sensitivity slider first.
- Camera orientation is assumed upright (`.up`); adjustable in `FaceMatcher`.

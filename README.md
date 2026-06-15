# Tuner

A native iOS guitar tuner built with SwiftUI and iOS 26 Liquid Glass.

![platform](https://img.shields.io/badge/platform-iOS%2026-blue)

## Features

- **Live pitch detection** — YIN autocorrelation (vDSP-accelerated) with a
  high-pass rumble filter, subharmonic guard, median smoothing, and
  parabolic interpolation; accurate to well under a cent on steady tones.
- **Watch-face dial** — 41-tick cent scale, spring-loaded needle, and a glass
  note disc that locks green with haptic feedback when you're in tune.
- **Auto string sensing** — the nearest string of standard tuning (E A D G B E)
  lights up as you play.
- **Reference tones** — tap any string to hear its pitch (auto-stops after 6 s).
- **Liquid Glass UI** — `glassEffect`, `GlassEffectContainer`, and an animated
  mesh-gradient backdrop whose glow tracks tuning accuracy.

## Building

Requires Xcode 26+.

```sh
xcodebuild -project GuitarTuner.xcodeproj -scheme GuitarTuner \
  -destination 'generic/platform=iOS Simulator' build
```

Or open `GuitarTuner.xcodeproj` and run. The simulator uses your Mac's
microphone, so the tuner works there too.

## Scripts

- `Scripts/dsp_test.swift` — standalone detector test against synthesized
  guitar tones (clean, detuned, rumble-polluted, and noise cases):
  `swiftc -O -o /tmp/dsp_test GuitarTuner/PitchDetector.swift Scripts/dsp_test.swift && /tmp/dsp_test`
- `Scripts/make_icon.swift` — renders the app icon:
  `swift Scripts/make_icon.swift GuitarTuner/Assets.xcassets/AppIcon.appiconset/AppIcon.png`

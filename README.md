# AMS Walk Through

A native iPhone and iPad app (iOS 26) that takes its owner through his other apps, one by one, every morning and every evening. One press on Start opens each app on the right page; coming back ticks the step. Steps, lists, a week grid with reminders, a Board of tiles, and a month history.

The whole specification, every detail, is in [`Docs/SPEC.md`](Docs/SPEC.md).

## The two folders

- `Core/` — the rules and the data (Swift package `WalkCore`): steps, lists, the week grid, how a walk-through runs, how two copies of the file merge, the month view, reminders. No screens, so its tests run anywhere in seconds.
- `App/` — the screens (SwiftUI), the iCloud file store, the permissions. `UITests/` holds one screen test per screen; `Tools/` holds the release and icon scripts.

## Build and test

```
xcodegen generate                      # makes AMSWalkThrough.xcodeproj (not kept in git)
swift test --package-path Core         # the rule tests
Tools/release.sh <build number>        # archive and upload to TestFlight (needs private keys in the environment)
```

Open the generated project in Xcode and run the scheme `AMSWalkThrough`. For pictures and screen tests start the app with `-demo` (invented data, never iCloud); the other arguments are in the specification.

## Nothing real goes in here

This repository is public. Nothing real ever goes into it: no real data, no keys, no key files, no personal notes. Every example, test and picture uses invented values. The App Store Connect key, its id and the helper script stay outside the repository and are given to `Tools/release.sh` through the environment.

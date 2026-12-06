# iOS client

Native iOS client for Pocket Nutrition. Behavioural twin of `pocket-nutrition/android`: both
vendor a tagged snapshot of `pocket-nutrition/contracts` and must behave identically without
sharing runtime code.

- API: <https://api.pocketnutrition.org>
- Organisation: <https://github.com/pocket-nutrition>

## Layout

| Part | What it is | Verified by |
|---|---|---|
| `Sources/PocketNutritionCore` | SwiftPM library, Foundation only. The behavioural contract shared with the web client and Android. | CI, on Linux, every push |
| `App/` + `PocketNutrition.xcodeproj` | SwiftUI app target. Also compiles the vendored design tokens. | A human, on a Mac |
| `contract/` | Vendored from `pocket-nutrition/contracts`. Never hand-edited. | `scripts/sync-contracts.sh --verify` |

## Build and test

```bash
# The shared core — exactly what CI runs.
swift test -Xswiftc -warnings-as-errors

# The contract has not drifted from its pin.
./scripts/sync-contracts.sh --verify

# The app target, unsigned. It has to be a scheme build: `-target` cannot resolve the Sodium package
# product that PocketNutritionVault depends on. A scheme build needs the iOS platform component.
xcodebuild -project PocketNutrition.xcodeproj -scheme PocketNutrition \
  -destination 'generic/platform=iOS Simulator' -configuration Debug CODE_SIGNING_ALLOWED=NO build
```

### Running it on a device

Two prerequisites, and each one fails in a way that names something other than itself.

**The iOS platform component** (Xcode → Settings → Components) is several gigabytes and is not part
of the Xcode download. Without it every scheme or device build fails with
`Unable to find a destination matching...`, which reads as a destination problem rather than the
missing component behind it.

**A signing team.** `DEVELOPMENT_TEAM` is deliberately absent from `project.pbxproj` so the checkout
stays clean for anyone; it comes from a gitignored `Local.xcconfig` instead, wired as the base
configuration for both Debug and Release. It has to be absent for that to work: a project-level build
setting overrides the project's base `.xcconfig`, so a committed team id would silently win over yours.
It had drifted back in at some point and was removed again — if you find yourself adding one, put it in
`Local.xcconfig`.

```bash
cp Local.xcconfig.example Local.xcconfig   # then set your own team id
```

This step is not optional. Skip it and every Xcode build stops before compiling with
`error: Unable to open base configuration reference file .../Local.xcconfig` — a missing base
configuration is a hard error, not a warning. That is the intended trade: a fresh clone refuses to
build until its owner names a team, rather than quietly attempting to sign as somebody else. The
error names the missing path, and the template sits beside it. `swift test` is unaffected — the
package does not go through Xcode.

A free Apple ID signs 7-day builds onto your own device, capped at three apps; the Apple Developer
Program is needed only for TestFlight and the App Store.

With both in place, open the project, select the device, ⌘R.

#### Installing from the command line

```bash
DEVICE=$(xcrun devicectl list devices | awk '/connected/ {print $3; exit}')

# -allowProvisioningUpdates is not optional here, and its absence names the wrong thing:
# "No profiles for 'org.pocketnutrition' were found ... Automatic signing is disabled".
# It reads as a project misconfiguration; it usually just means the last free 7-day profile lapsed
# and a new one has to be minted.
xcodebuild -scheme PocketNutrition -destination "id=$DEVICE" \
  -configuration Debug -allowProvisioningUpdates build

APP=$(xcodebuild -scheme PocketNutrition -destination "id=$DEVICE" -configuration Debug \
  -showBuildSettings | awk -F' = ' '/ TARGET_BUILD_DIR/{print $2; exit}')/PocketNutrition.app
xcrun devicectl device install app --device "$DEVICE" "$APP"
xcrun devicectl device process launch --device "$DEVICE" org.pocketnutrition
```

## Licence

See `CONTRIBUTING.md` for the first-time setup (including the `Local.xcconfig` signing step), the
full build/test commands, what's allowed without asking versus what needs a maintainer's sign-off, and
the PR process. Bug and feature templates live under `.github/ISSUE_TEMPLATE/`.

## Acknowledgments

This app was inspired by the excellent [OpenNutriTracker](https://github.com/simonoppowa/OpenNutriTracker).
Trying to improve on its interface and
support ingredients we curate ourselves is what led to building a dedicated API and backend for
this app, rather than tracking nutrition entirely on-device.

## Licence

MPL-2.0 — see `LICENSE`.

Pocket Nutrition uses two tiers: the backend (`api`, `ml`, `ingest`, `community`, `data`,
`knowledge`) is AGPL-3.0-or-later; the client chain (`contracts`, `android`, **this repo**) is
MPL-2.0, because AGPL's terms conflict with the App Store's distribution terms and MPL-2.0's don't.

### Rules for contributors

- Header every new source file with `SPDX-License-Identifier: MPL-2.0` (Exhibit A).
- **Never attach Exhibit B** ("Incompatible With Secondary Licenses"). It would make this code
  un-combinable with the AGPL backend repos.
- Never copy code from an AGPL backend repo into this one — it would put AGPL code in a shipped
  binary and re-break App Store distribution. Copying the other direction is fine.
- Never copy from a GPL-licensed reference implementation: it cannot be relicensed as MPL-2.0, and
  its §10 would re-impose the App Store problem. Treat it as a **behavioural specification only** —
  reading it and describing what it does in prose is permitted; translating its code to Swift is a
  derivative work.

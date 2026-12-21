# How Signet is built

Signet is one Swift package (`Package.swift`): an executable target in `Sources/Signet`
and its tests in `Tests/SignetTests`. `build.sh` turns the executable into a signed
`Signet.app` with `Resources/Info.plist`.

## Source files

| File | Lines | Role |
|------|------:|------|
| `Agents.swift` | 70 | Claude Code sessions waiting on you. |
| `App.swift` | 16 | Entry point. |
| `AppDelegate.swift` | 223 | Menu bar item, shortcuts and settings. |
| `HotKeys.swift` | 67 | Global shortcuts through the Carbon hot-key API (needs no Accessibility permission). |
| `Localization+Updates.swift` | 22 | Strings of the update prompts. |
| `Localization.swift` | 92 | Interface strings in English, French, Spanish, German and Japanese, picked from the system language. |
| `Model.swift` | 160 | Items (app window, page, document) and threads; storage on disk. |
| `Panels.swift` | 355 | Smart Return card, notes, tasks and waiting agents. |
| `Prefs.swift` | 40 | Settings (what counts as an interruption, excluded apps…). |
| `Restore.swift` | 33 | Reopens the apps, pages and documents of a thread. |
| `Tracker.swift` | 260 | Follows the front app, window, document and tab, and cuts threads when you step away, lock, sleep or take a call. |
| `Updater.swift` | 313 | In-app updates: reads the latest GitHub release, downloads the `.zip`, checks that the new app satisfies the running app's code-signing requirement, then swaps it in and relaunches. |
| `Util.swift` | 122 | Non-activating panels. |

## Tests

`swift test` runs `SignetTests.swift`. They cover the logic that runs without the
interface; screens are checked by hand.

## Continuous integration

- `.github/workflows/ci.yml`: on every push and pull request, builds the app and runs the tests on a Mac.
- `.github/workflows/release.yml`: on a push to `main` whose `CFBundleShortVersionString` has no
  release yet, tests, builds, signs and publishes `Signet.dmg` (downloads) and `Signet.zip`
  (in-app updates). Without the signing secrets it stops with a notice.

## Updates

`Updater.swift` reads the latest release of this repository, downloads the `.zip`, checks with
`codesign` that the new app satisfies the running app's designated requirement (same certificate),
then replaces the app and relaunches it.

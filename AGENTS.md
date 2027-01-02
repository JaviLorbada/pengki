# Repository Guidelines

## Layout
- `Sources/PengkiKit`: scanning, measuring, the path policy, cleaning and the report. No AppKit except where a macOS API needs it.
- `Sources/pengki`: the command line tool. Run under the original script's name, `devclean`, its output is the bash script's, byte for byte.
- `Sources/PengkiApp`: the SwiftUI app: the window, Settings and the menu bar item. A folder per kind of piece: `App`, `Protocols`, `Intents`, `Models`, `ViewModels`, `Values`, `Views` (a folder per screen), `System`, `Debug`.
- `Tests/PengkiKitTests`, `Tests/PengkiAppTests`: Swift Testing. The app's tests use the app's folders. Fixtures in `Tests/PengkiKitTests/Fixtures`.
- `Sounds`: the crunch of a bite, in five takes, which the app carries.
- `skills`: what a coding agent reads to ask `pengki` what takes up space. It only ever reports; a test holds it to that.
- `.agents/skills`: how a job is done here, step by step, for a coding agent working on Pengki. Each has a link in `.claude/skills`, where Claude Code looks. Read the `SKILL.md` that fits before you start, such as `open-pull-request` before you push. None of it ships.
- `Scripts`: packaging, lint, release, the parity checks, the benchmark and the debug captures.
- `docs`: architecture, design, development, packaging, parity with the bash script, releasing.

## App architecture
- `docs/architecture.md` draws it, and the README shows its first diagram. The diagrams change in the same commit as the code they draw.
- `AppCoordinator` builds the dependencies and every model, and wires one model's events to the others. No view reads it; the scenes put its models in the environment with `environment(models:)`.
- Shared models hold what several screens read: `ScanModel` (the rows, the scan, the listings, the last scan; only it changes the rows), `CleaningModel` (with `UnrecognizedCleaning`, its part for the folders Xcode didn't make), `CleanedModel` (the record of what was cleaned), `QuitModel` (whether the app can quit, through `QuitAsking`), `MarksModel`, `RunningAppsModel`, `UpdatesModel` (Sparkle, through `AppUpdating`), `DockModel` (the Dock icon, through `DockIconShowing`), `LargeThingsModel` (what else is big on the Mac, which no clean and no total ever holds). Only they call the kit.
- A view model per screen, or per panel with actions of its own, holds what it owns: `WindowViewModel`, `OverviewViewModel`, `RingBitesViewModel` (what the ring's bites are felt and heard as), `KeptFoldersViewModel` (kept build folders: their rows' warning and the inspector's list), `UnrecognizedFoldersViewModel` (the folders in a custom DerivedData location that Xcode didn't make), `XcodesViewModel`, `RuntimesViewModel`, `SimulatorsViewModel`, `WorktreesViewModel`, `AndroidViewModel`, `AgentsViewModel` (a coding agent's screen), `BiggestThingsViewModel` (the biggest things of every screen in one list; with `BigThingRemoval`, its part for moving one without a screen to the Trash), `CleanedViewModel` (what was cleaned in the last days), `MenuBarViewModel` (the menu bar item's panel), `SettingsViewModel` (Settings' Open at login, through `LoginItemRegistering`), `CommandLineToolViewModel` (Settings' Command Line tab, through `AppLinking` and `SkillLinking`). They call the shared models, never the kit.
- Models and view models take each other through the protocols in `Protocols`, each named for what its user reads: `ScanResults`, `Listings`, `ScanRows`, `Marking`, `RunningApps`, `Cleaning`, `PanelCleaning`, `CleaningTotals`, `CleanedReading`, `CleanStopping`, `ScanStopping`, `RecordWriting`, `Navigation`, `Scanning`, `UpdateChecking`, `LargeThingsFinding`, `LargeThingMoving`, `WholeMacGiving`, `WholeMac`; and `Cleaner`, the kit's engine as a clean sees it, which only taking the rows hands out. Only `AppCoordinator` names the classes. `Preferences` is passed as it is.
- App Intents, in `Intents`, take the protocols as `@Dependency` properties. `PengkiApp.init` registers them, not the coordinator, so no test touches `AppDependencyManager.shared`. `perform()` only calls them: what it decides goes in a value or a model's method.
- No protocol for the coordinator, which nothing depends on, or for a view model as its views see it: views take the class from the environment.
- A protocol whose callers and conformers live on the main actor is `@MainActor` as a whole, not member by member, as `AppUpdating`, `AppActivating` and `DockIconShowing` are; each conformer says `@MainActor` itself. Only a protocol that crosses actors is `Sendable`.
- Numbers and words are plain values, tested without a model: `Tally`, `StatusText`, `CleanPrompt`.
- A status takes its color from `StatusColor`, by what it means (`docs/design.md`, Status colors); a view never names a hue. A better color changes there, for every screen.
- A sheet or an alert that asks something takes its buttons from `QuestionButtonsView` or `AlertButtonsView`, and a `QuestionAction` says whether what goes can come back (`docs/design.md`, The buttons of a question).
- A view takes from the environment only the models it reads; rows, cells and ring segments take values.
- A view holds no logic and calls no AppKit or system API. It binds, calls its models' methods and uses SwiftUI's own environment actions (`openWindow`, `openSettings`); anything else goes through its view model.
- Only what a view binds is settable (the screen, the chart, the Trash toggle, an open sheet); other state changes through a method named for what it does.
- New state goes in the model that owns it. No model grows into the app: past SwiftLint's limits, it splits.
- A new file goes in its kind's folder; a new screen gets a folder under `Views`, its view model goes in `ViewModels`, and its tests in the same folders under `Tests`.
- Under `Sources/PengkiApp/Views`, give types that directly conform to `View` a `View` suffix, including private helpers.
- Each model and view model has its own test file, named after it, that builds it with fakes for the protocols it takes (`Tests/PengkiAppTests/Support/Fakes.swift`). Only the coordinator's tests, the end-to-end tests in `Flows` and the view tests build the whole app.

## Apple's APIs
- Before using an Apple API, read its current documentation, and for anything a person sees, the Human Interface Guidelines.
- Follow what the current SDK recommends over older patterns.

## Swift
- `let` unless it must change, then `private(set) var`. Private unless something else uses it.
- One type per file, named after it. No new `static` unless there is no other way.
- Bodies of `if`, `guard` and `Task` go on their own lines.

## Build, test, lint
- `make build`, `make test` (Swift Testing, in parallel), `make lint` (strict), `make format`.
- `make lint` enforces the house rules too (`custom_rules` in `.swiftlint.yml`): a `View` suffix under `Views`, no free functions, `Mutex` not `NSLock`, status colors by meaning, only the ring's total rolling its digits, and Swift Testing with backticked test names.
- `make check DOTFILES=<dotfiles checkout>`: lint, the tests and the acceptance suite at once, a line per check and what failed. Use it before a pull request, rather than one after the other.
- On a Mac with other sessions, build and test through `make`, or put `Scripts/turn.sh` before a heavy command of your own, such as `swift test --filter`: two run at a time, from any checkout, and the rest wait. `make test FILTER=WorktreeTests` runs some of the tests. A wait counts towards your tool's time limit, so run them in the background.
- `make acceptance DOTFILES=<dotfiles checkout>`: the bash script's bats suite against the binary, then both side by side on a fake home.
- `make app` packages `build/Pengki Dev.app`, a development build with its own name, icon, bundle id and data, so it runs beside the released app; `make release` zips the tool and the released app into `dist/`.
- When your work is on main, delete your temporary files outside the repository, and only those. `make tidy` says which worktrees can go.
- Never `sleep` to wait for a command you started: run it in the background and carry on, or in the foreground when nothing else can be done.
- Swift 6 strict concurrency and zero warnings. The dependencies are swift-argument-parser, for the tool, and Sparkle, which updates the app; ask before adding one.

## Safety rule
- Never run the tool or the app in `--run` or any deleting mode against a real home folder. Report mode is fine. No build stops you: a development one only asks first, even with `--yes` (`ProtectedHome`), and that question is for a person to answer.
- Deletion is exercised only in tests, against a fake home in a temp folder, with fake tools, so simctl and brew never really run.
- Never pass `--yes` outside tests.
- Never delete, move or trash anything under `~/Library` by hand.
- Never start the released app. Open Pengki Dev by its full path.
- Open no window, capture or recording while someone may be at the Mac, without their yes.
- Nothing that asks for an administrator password, and don't drive System Settings.

## Commits
- The smallest set of atomic commits that tells the change's story: each one reviewable idea, and each leaves the repository building with its tests passing.
- A short, self-explanatory subject in the imperative. A body only when the diff doesn't make the reason clear.
- No co-author or "Generated with" lines, whatever your tool suggests. No names of people or employers.
- Changes land through pull requests that pass CI. Open drafts freely; marking one ready, merging and tags wait for the maintainer's word.

## Writing
- New and changed text follows the principles of [Simplified Technical English](https://www.asd-ste100.org): short sentences, one instruction in each, active voice, one meaning per word. This covers docs, pull requests, `changes`, the app's warnings and questions, and messages to the maintainer. Release notes keep their own voice.
- Never drop a name, an exact figure or the reason for a warning to make a sentence shorter. Leave old text as it is until you change it.
- `.agents/skills/write-simple-english/SKILL.md` has the checklist and Pengki's words, such as when to say clean, remove or delete for good.

## Tests
- Swift Testing, with backticked sentence names: ``@Test func `skips folders git tracks`()``.
- Every test makes its own temp folder and fakes what has side effects through `Dependencies` and the app's seams (`AppQuitting`, `AppUpdating`, `LoginItemRegistering`, `AppBundleMoving`, `AppLinking`, `SkillLinking`, `AppFinding`, the preferences, scan memory, cleaned record and notification stores), and the other models through their protocols. No test checks for updates: the coordinator has no updater unless handed one. Nothing shared, nothing `.serialized`; `swift test --parallel` must pass.
- No stubs on `PATH` in Swift tests. They belong to the bats suite, which runs the built binary as a user would.
- The bats suite is the acceptance test: 57 of 57, and `Scripts/compare.sh` identical.
- Tests passing isn't seeing it work. Before saying a change a person can notice works, follow `.agents/skills/verify-pengki/SKILL.md`: use it on a fake home and leave proof.

## Pull requests
- Small: under about 300 lines with its tests, and one change a person can notice. Stacks are fine.
- `.agents/skills/open-pull-request/SKILL.md` has the steps: checks, description, pictures and reviews.
- For anything a user would notice, a line in a file of its own, `changes/<what-changed>.md`, never in `CHANGELOG.md`; and README.md kept current.
- CodeRabbit reviews code, not docs or tooling, when asked once CI is green: one review an hour. Codex reviews each pull request once it is ready, against the Code Review Rules below; when it changes what gets deleted, ask on the draft.
- Check that a finding is true before fixing it, in a new commit. Answer each one with the fix, or why there is none, and resolve its thread. Only the maintainer dismisses a review.
- Rebase or force-push only your own branch.
- Say the maintainer approved something only if they did.

## Code Review Rules
Pengki deletes files on people's Macs. Report what would go wrong for them, with the steps that show it. Leave style to `make lint`. Treat a wrong deletion as P0, and the rest of these as P1.

### What gets deleted
- Every path passes `PathPolicy`, and what kept it safe in the scan (git, a repository inside, Xcode closed) is asked again right before it goes.
- An answer Pengki couldn't get, from a failed command, a time limit or an unreadable folder, keeps the folder and says so. It never counts as "nothing there". Except a worktree someone asked to remove, and a big thing someone asked to move to the Trash: Pengki says what it couldn't tell, and the person decides.
- What the app moved to the Trash can be put back, also when only part of an item went or a first Put Back failed.

### Counts that lie
- Sizes, counts and words say what really went: not a part shown as the whole, a skipped or missing folder counted as cleaned, an unknown size shown as zero, or full progress taken for done.

### Main actor and concurrency
- State read before an `await` may have changed after it, and an older scan or clean must not overwrite a newer one's result.
- No slow work on the main actor, and no new `@unchecked Sendable` or `nonisolated(unsafe)` without a reason beside it.

### Architecture
- The change follows the App architecture list above, and `devclean`'s output stays the bash script's.

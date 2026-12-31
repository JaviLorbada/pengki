<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/icon/readme-dark.png">
  <img width="128" alt="Pengki's five-colour glass ring with a bite out of the blue segment, on a faint grid" src="docs/icon/readme-light.png">
</picture>

# Pengki

**Get your disk space back from your developer tools.**

Xcode, Swift packages, npm, Homebrew and the rest leave gigabytes of caches
behind. Pengki shows you where they are, and cleans only what you pick.

**[Download for Mac](https://github.com/JaviLorbada/pengki/releases/latest)** · free and open source · macOS 26 on Apple silicon

[![CI](https://github.com/JaviLorbada/pengki/actions/workflows/ci.yml/badge.svg)](https://github.com/JaviLorbada/pengki/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/JaviLorbada/pengki?include_prereleases&sort=semver)](https://github.com/JaviLorbada/pengki/releases)
![macOS 26 on Apple silicon](https://img.shields.io/badge/macOS-26_on_Apple_silicon-blue)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshot-dark.png">
  <img alt="The Pengki window: a ring of what each cache holds, the items to clean, and the inspector for DerivedData" src="docs/screenshot-light.png">
</picture>

## What it does

- **See where the space went,** as a ring or as blocks.
- **Clean only what you pick:** a whole cache, or just one project's.
- **Change your mind.** The app moves things to the Trash, so you can put them
  back.
- **Find what you forgot:** old simulators, runtimes and git worktrees, flagged
  for you, with the biggest things in one list.
- **See what coding agents keep,** like Claude's and Codex's caches.
- **See what you cleaned** in the last 7, 30 or 90 days, cache by cache.
- **Keep an eye on it** from the menu bar, with your free space, a scan once a
  day, and a checkbox for each cache to clean.

It knows Xcode, SwiftPM, CocoaPods, Gradle, Cargo, npm, Homebrew and more.
[See everything it cleans](docs/guide.md#what-it-cleans).

## Get started

1. Download `Pengki-<version>.zip` from the
   [latest release](https://github.com/JaviLorbada/pengki/releases/latest),
   unzip it, and move Pengki to Applications. Or install it with
   [Homebrew](https://brew.sh): `brew install --cask javilorbada/tap/pengki`.
2. Open it. It scans right away, and marks nothing.
3. Mark what you don't need, and press Clean.

[The guide](docs/guide.md) has the rest: every screen, the shortcuts, and
answers to common questions.

## Is it safe?

Fair question, for an app that deletes files.

- **You decide.** Nothing goes until you say so.
- **It cleans what your tools can make again:** caches, build folders and
  downloaded packages. Your next build takes longer, or needs an `npm install`
  first.
- **It asks when there's no way back.** Simulators and Homebrew's files can't
  go to the Trash, so Pengki checks with you first.
- **When in doubt, it keeps the folder.** It won't clean a build folder that
  git tracks.
- **It says what you'd lose.** A worktree with uncommitted changes goes only
  after Pengki has named them, and to the Trash.

[Every rule it follows](docs/safety.md).

**And private?** Yes. Pengki collects nothing. The app only goes online for its
own updates, from GitHub, and it looks for them by itself only if you say yes.

## Prefer the terminal?

`pengki`, the command line tool, comes with the app: Install in Settings >
Command Line. Homebrew installs it with the app. It is also on the same
[download page](https://github.com/JaviLorbada/pengki/releases/latest).

```bash
pengki          # lists what you could clean, and deletes nothing
pengki --run    # asks, then deletes those caches for good
pengki --json   # the same list as JSON, for scripts and coding agents
```

[More about the command line](docs/guide.md#command-line).

## Why Pengki?

It began as a bash script, for when Xcode's leftovers filled my disk. Then
every branch got its own worktree, and every worktree its own build folder. On
my Mac today Pengki finds 64 GB it can give back.

A pengki is the woven bamboo dustpan of Indonesia and Malaysia. It only takes
what you sweep into it. Until version 0.10.0 the app was called DevSweep.

## Support

Found a bug, or have an idea?
[Open an issue](https://github.com/JaviLorbada/pengki/issues). If Pengki could
delete something it shouldn't, please [tell me privately](SECURITY.md).

If it gave you some disk back, you can support it on
[GitHub Sponsors](https://github.com/sponsors/JaviLorbada) or
[Ko-fi](https://ko-fi.com/javilorbada).

## For developers

Pengki is one Swift package: `PengkiKit` scans, measures and cleans, and the
SwiftUI app and the command line tool sit on it. Each screen has a view model,
with shared models underneath, and each is tested on its own.

```bash
make app     # builds build/Pengki Dev.app, beside the released app
make test
make lint
```

```mermaid
flowchart TB
  subgraph Views["Views · SwiftUI"]
    direction LR
    Screens["Overview · Cleaned · Xcodes · Runtimes<br/>Simulators · Worktrees · Android<br/>coding agents"]
    Chrome["Sidebar · header · inspector<br/>menu bar · Settings"]
  end

  subgraph ViewModels["View models · one per screen"]
    direction LR
    WindowVM[WindowViewModel]
    OverviewVM[OverviewViewModel]
    BitesVM[RingBitesViewModel]
    KeptVM[KeptFoldersViewModel]
    UnrecognizedVM[UnrecognizedFoldersViewModel]
    XcodesVM[XcodesViewModel]
    RuntimesVM[RuntimesViewModel]
    SimulatorsVM[SimulatorsViewModel]
    WorktreesVM[WorktreesViewModel]
    AndroidVM[AndroidViewModel]
    AgentsVM[AgentsViewModel]
    BiggestVM[BiggestThingsViewModel]
    CleanedVM[CleanedViewModel]
    MenuBarVM[MenuBarViewModel]
    SettingsVM[SettingsViewModel]
    ToolVM[CommandLineToolViewModel]
  end

  subgraph Models["Shared models · one source of truth"]
    direction LR
    Scan[ScanModel]
    Cleaning[CleaningModel]
    Cleaned[CleanedModel]
    Marks[MarksModel]
    Large[LargeThingsModel]
    Apps[RunningAppsModel]
    Updates[UpdatesModel]
    Dock[DockModel]
    Rename[AppRenameModel]
    Quit[QuitModel]
  end

  subgraph Kit["PengkiKit"]
    Engine
    Rules["Scanners · PathPolicy<br/>SizeMeasurer · cleaning"]
    Deps["Dependencies<br/>live, or fake in tests"]
  end

  Coordinator["AppCoordinator<br/>builds the models, hands each<br/>the others, wires their events"]
  Values["Tally · StatusText · CleanPrompt<br/>numbers and words, as plain values"]
  Seams["App seams<br/>preferences · last scan · what was cleaned · notifications<br/>quitting · asking before quitting · opening links · revealing in Finder · copying<br/>updates · the Dock icon · bringing forward, quitting<br/>opening at login · the app's own file<br/>the tool's link · changes of Space · the trackpad's ticks<br/>the crunch"]
  CLI["pengki<br/>command line"]
  Intents["App Intents<br/>Spotlight · Shortcuts"]
  Mac[("macOS<br/>files · Trash · simctl · brew · git")]
  GitHub[("GitHub<br/>the latest release's appcast")]

  Views -->|"read state, call methods"| ViewModels
  Views -->|"read state, call methods"| Models
  ViewModels -->|"through protocols"| Models
  Intents -->|"through protocols"| ViewModels
  Intents -->|"through protocols"| Models
  ViewModels -.-> Values
  Models -.-> Values
  Models -->|"async calls, scan events back"| Engine
  Models --> Seams
  Views -->|"the Help menu's links"| Seams
  Seams -->|"Sparkle: the update check"| GitHub
  CLI --> Engine
  Engine --> Rules
  Rules --> Deps
  Deps --> Mac
  Coordinator -.->|creates| ViewModels
  Coordinator -.->|creates| Models
```

Arrows point the way calls go; state comes back up through Observation. To read
the code, start at `Sources/PengkiApp/App/AppCoordinator.swift`, where
everything is built and wired.

- **Work on it:** [contributing](CONTRIBUTING.md),
  [development](docs/development.md) and [the code's rules](AGENTS.md)
- **How it's made:** [architecture](docs/architecture.md),
  [design](docs/design.md) and
  [parity with the original script](docs/parity.md)
- **How it ships:** [releasing](docs/releasing.md) and
  [packaging](docs/packaging.md)

## License

The [MIT license](LICENSE) covers the code. The name "Pengki", the app icon and
the screenshots aren't included. If you publish your own version, give it a
different name and icon. To build Pengki for yourself, or to send a pull
request, you can leave both as they are.

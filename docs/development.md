# Development

## Requirements

- macOS 26, and Xcode 27 or newer (Swift 6.4).
- For the acceptance suite, [bats-core](https://github.com/bats-core/bats-core)
  and a checkout of the [dotfiles repository](https://github.com/JaviLorbada/dotfiles),
  which holds the original bash script and its tests.
- For lint, SwiftFormat, SwiftLint, ShellCheck and actionlint.

```bash
brew install bats-core swiftformat swiftlint shellcheck actionlint
```

## The three test layers

1. **Swift Testing** (`make test`): the kit and the app, in parallel. Each
   test builds a fake home in its own temp folder and fakes simctl, brew, the
   Trash and, when time matters, the clock through `Dependencies`, so no test
   touches your home folder. Git is the real one, run on the fake home.
2. **The bats suite** (`Scripts/bats.sh <dotfiles>`): the bash script's own
   tests, unchanged, run against the Swift binary. This is the acceptance
   test, and must pass in full. Up to eight bats share the tests, `JOBS=1`
   runs them in order, and extra bats arguments do too.
3. **Side by side** (`RUN=1 Scripts/compare.sh <dotfiles>`): the bash script and
   the binary on identical fake homes with the same stubs on `PATH`, comparing
   what they print, their exit status, the tools they call and the folders
   left after `--run`.

`make test FILTER=WorktreeTests` runs only the tests whose names match.

With several checkouts at work on one Mac, `make`'s heavy commands take turns,
two at a time, through `Scripts/turn.sh`; one that waits says what for.
`PENGKI_TURNS=4 make test` allows four, and `PENGKI_TURNS=0` doesn't wait.

`make acceptance DOTFILES=<dotfiles>` runs layers 2 and 3; `<dotfiles>` is
the checkout's full path. `make check DOTFILES=<dotfiles>` runs all three and
lint at the same time, after one build, and prints a line per check with what
a failed one said; `LOGS=<folder>` keeps their whole output. CI runs all three on one Mac, in the Build and test
job, the last two against the dotfiles commit pinned in
`.github/workflows/ci.yml`, side by side even when the bats suite fails. The
Parity check says how those two went. The job also builds debug and release
with warnings as errors, the release build beside the parity checks.

Both checks are skipped when there is nothing new to test: a pull request that
changes only documents, scripts and workflows neither check uses, or a push
to main whose code already passed there. That its pull request passed isn't
enough, as that may have started from an older build. The list is in `ci.yml`;
anything not on it is tested.

A pull request's build starts from main's last one, kept in GitHub's cache,
and compiles what differs. Main always builds from nothing, so a mistake an
incremental build hid shows there. `Scripts/date_by_content.sh` gives the
files the dates that make this work.

CodeQL scans the Swift code each night main's has changed, every Monday, and
when asked: `gh workflow run codeql.yml`.
When no Mac takes a job of CI's or CodeQL's within 12 minutes,
`.github/workflows/rerun.yml` cancels the run and starts it again, for up to
five hours, so a red check is about the code. After that, or on a fork's pull
request, a person re-runs it. Every Action is pinned to a commit, with its
release in a comment.

## When CI fails

The run's summary page has a table of every failure, linked to its line: what
was expected, and what came instead. The first ten are also annotations in
the pull request's Files tab. When both sides are text of several lines, such
as the report, what came instead is the first line that differs. A run that
crashes says so, with the crash's message.

`Scripts/test_report.sh` writes both from Swift Testing's event stream, and
folds every value Swift Testing listed into the report step's log. It reads
version 6.4 of the stream and fails on any other: when a new Xcode changes the
format, change `ci.yml` and the script together. To read a run the same way
on your Mac:

```sh
swift test --parallel --quiet --event-stream-output-path /tmp/tests.jsonl --event-stream-version 6.4
Scripts/test_report.sh /tmp/tests.jsonl
```

A crash's message is only in the tests' own output: save that to a file and
give it as the second argument.

## Lint and format

`make format` rewrites `Sources` and `Tests` with SwiftFormat. `make lint`
checks them with SwiftFormat and SwiftLint, the scripts with ShellCheck and
the GitHub workflows with actionlint, and fails on any warning. CI runs the
same checks, on the versions `ci.yml` pins, so format before you commit.

The `custom_rules` in `.swiftlint.yml` hold the house rules AGENTS.md states.
Each warning says what to do instead.

`Scripts/check_branch.sh` reads a branch's commits for what no build or test
sees: how they are written, paths of someone's home and keys in any of them,
their size, the change file, the diagrams, and what the pull request's
description needs. CI's Lint job runs it on every pull request, where a FAIL
stops it and a note doesn't. The steps from there are in
[open-pull-request](../.agents/skills/open-pull-request/SKILL.md).

`make analyze` finds unused imports and declarations with SwiftLint's
analyzer. It builds everything from clean in `.build/analyze`, which takes
several minutes, and CI doesn't run it, so run it after you add, move or
delete code. A line it reports but the code needs ends with
`// swiftlint:disable:this <rule> - why`.

## Recording a scan in Instruments

The kit marks its work with signposts, under the subsystem
`com.javilorbada.devsweep`: the whole scan and its listings in `Scan`, each
item and each folder walked, with its size, in `Measure`, and each item
cleaned in `Clean`. To see them, record a report and open the trace:

```bash
swift build -c release --product pengki && mkdir -p build
xcrun xctrace record --template 'Time Profiler' --instrument os_signpost \
  --output build/scan.trace --launch -- .build/release/pengki
open build/scan.trace
```

Instruments shows folders' paths only in a recording it launched; the
unified log keeps them private. To record the app, choose Pengki Dev as the
target in Instruments, with the same template and instrument.

## Timing a scan

`make benchmark` times the tool's report on a fake home of 1.8 million files
and folders, with stubs for simctl and brew, and prints the median of five
runs. It takes a few minutes and never passes `--run`. To compare builds,
give the runs and the tools, which take turns on one home:

```bash
Scripts/benchmark.sh 7 /tmp/before/pengki .build/release/pengki
```

`SCALE=2` doubles the projects, DerivedData folders and simulators; `KEEP=1`
keeps the home, for a recording in Instruments.

## Looking at the window without clicking

`Scripts/snapshot.sh` opens a debug build on a fake home and draws its window
into PNG files, without screen recording permission:

```bash
WIDTH=1280 Scripts/snapshot.sh build/snapshots overview runtimes-light
SELECT=swiftpm-builds CHART=blocks WIDTH=1280 Scripts/snapshot.sh build/snapshots overview
SETTINGS=Items HEIGHT=1000 WIDTH=1280 Scripts/snapshot.sh build/snapshots settings
MENU=Help WIDTH=1280 Scripts/snapshot.sh build/snapshots help-menu-light
MENU=1 BEHIND=black WIDTH=1280 Scripts/snapshot.sh build/snapshots panel-light
SCROLL=200 HEIGHT=700 WIDTH=1280 Scripts/snapshot.sh build/snapshots overview-light
```

To use the window rather than look at it, `STEPS` clicks and types in it, with
a picture after each step. `TOOL` runs the command line tool on the same fake
home instead. Both list what went from that home and what stayed, and neither
can write outside it. [The skill](../.agents/skills/verify-pengki/SKILL.md)
says how to check a change with them.

```bash
WIDTH=1280 STEPS="click:npm cache, npm;key:down" Scripts/snapshot.sh build/verify overview
TOOL="--run --skip homebrew" Scripts/snapshot.sh build/verify clean
```

The README's two pictures come from `README=1`, which fills the fake home with
gigabytes that take no room and with things last used months ago. The clicks
mark three items:

```bash
CLICK="300,466;300,645;300,736" README=1 RELEASE_LOOK=1 SIDEBAR_WIDTH=248 WIDTH=1280 \
  Scripts/snapshot.sh build/snapshots overview overview-light
```

The top of the script lists its screens and options, and the top of
`Sources/PengkiApp/Debug/DebugLaunch.swift` the `PENGKI_` variables behind
them. With `WIDTH`, `PROBE=1` also writes whether every column fits the
window: check a layout change at 900, 1100, 1280 and 1400 points.

Once the scan is done the script brings the app forward, or its window would
draw inactive while you work in another app. With the screen locked nothing
can; `ACTIVE=1` then draws the window active, though not its checkboxes and
prominent buttons. Once the display sleeps, there is nothing to capture.

## Opening the latest build

```bash
make app && Scripts/open_app.sh
```

`make app` builds Pengki Dev, which has its own icon, bundle id, settings and
last scan, so it runs beside the Pengki you installed. `open` alone would
bring a running Pengki Dev forward, old build and all. `Scripts/open_app.sh`
quits it first, then opens the new one and says which commit it was built
from.

When it can't, it opens nothing and says why. Mostly that is one of two:

- the terminal has no Automation permission to quit Pengki Dev;
- a commit since the build changed what goes into the bundle: run `make app`
  first. It doesn't see uncommitted edits, so run it after those too.

Pengki Dev can delete for good in your own home folder. It starts with Move to
Trash on, whatever you chose last time, and each question before deleting for
good says that this is a development build. A debug `pengki --run` asks there
even with `--yes`, and stops without a terminal to ask in. To try deleting
without touching your own files, set `HOME` to a folder outside your home, with
stubs for `xcrun` and `brew` first on `PATH`, as `Scripts/snapshot.sh` does: the
real ones work on your real simulators and Homebrew whatever `HOME` says.

## Clearing finished worktrees

`make tidy` lists this repository's git worktrees with their sizes, and says
which can go: no changes, no ignored file that matters by the rule in
[safety.md](safety.md), every commit on GitHub's main, no lock, nothing
running in them, and no commit, checkout or other move of HEAD in the last day,
as a session may only be waiting. Any doubt keeps one, and it says why.
`make tidy REMOVE=1` removes those, and their local branches. `HERE=1` looks
only at the worktree it runs in, however recently it was used. It never forces
git, and leaves GitHub's branches alone.

## Commits and pull requests

[AGENTS.md](../AGENTS.md) has the rules for both.

Who reviews a pull request:

| Reviewer | When | What it reads for |
|---|---|---|
| Codex | When it is marked ready, or when asked with `@codex review`, which works on a draft | AGENTS.md's Code Review Rules; it posts only what is serious |
| CodeRabbit | When asked with `@coderabbitai review`, one an hour, on code | AGENTS.md; most of its findings are in the review's text, not on the lines |
| The maintainer | Last | Everything |

A push isn't reviewed again unless someone asks. At its usage limit Codex says
so in a comment, and nothing waits for it.

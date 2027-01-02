# Using Pengki

What each part of the app does, every item Pengki cleans, and the command
line. What it will and won't delete is in [safety.md](safety.md).

[Clean](#clean) · [Also worth a look](#also-worth-a-look) ·
[Menu bar](#menu-bar) · [Shortcuts](#shortcuts) ·
[What it cleans](#what-it-cleans) · [Command line](#command-line) ·
[Install and update](#install-and-update) · [Questions](#questions) ·
[Uninstall](#uninstall)

## Clean

Pengki scans when it opens, unless you turn off "Scan when Pengki opens" in
Settings. Open its window again less than an hour after the last scan, and that
scan and your marks are still there. Pengki scans again if you stopped that scan,
or changed the items or the project folders in Settings after it. A new scan
clears your marks. Mark items and press Clean at the bottom of the window, or
click Clean on a row to clean that whole item.

- **Look at one cache.** Click it in the sidebar, the ring's inner circle or
  its legend: the list then has only its items, and so do Mark all, Mark none
  and Clean. What you marked in other caches stays marked, and the bottom of
  the window says how many there are. Overview brings them all back.
- **Clean part of an item.** Select it, mark single DerivedData projects,
  shared caches or build folders in the inspector, and press the inspector's
  Clean.
- **See what comes after.** Select an item, and What happens in the inspector
  starts with it. "Rebuilds" means your next build makes it again and takes
  longer, or Xcode does for a device. Its Swift packages come back from the
  SwiftPM cache, or from the internet if they aren't in it, so keep that cache
  if you'll be offline.
  "Downloads again" means it comes from the internet when you next need it;
  `node_modules` and Pods wait for you to install them. "Nothing to redo" means
  you can forget about it.
- **See what you still use.** "In use now" means Xcode is open and working in
  the item. An orange "144 days unused" means it has sat for a while, or
  "unchanged" where Pengki only knows when it last changed. The inspector says
  it for each folder and project, and sorting by Last Used puts the longest
  unused first.
- **Check the yellow warnings.** They mark a build folder with a git
  repository inside, which the inspector lists under Kept, with where the
  repository sits. Cleaning the whole item takes that folder too, edits and
  all, so Pengki asks first. You can also clean it on its own from there. A
  repository that appeared after the scan keeps its folder: scan again to
  see it. A shared package cache, or a project in DerivedData, gets one when
  it has the commits of a git worktree you made from a package's clone. The
  warning says where the worktree is: push its commits before you clean.
- **Pick what doesn't count.** Pengki leaves a build folder that holds an Xcode
  archive out of every size, and so one in a worktree that changed in the last
  two hours. The item's row says how much that is, and the inspector lists the
  folder with a yellow badge that says why. It goes only when you mark it there,
  after a question, and one with an archive always goes to the Trash.
- **See what isn't Xcode's.** If you moved DerivedData to a folder that holds
  other things, the inspector lists the folders Xcode didn't clearly make
  under Not made by Xcode, with a button to reveal each in Finder. Cleaning
  DerivedData leaves them alone. To clean one, mark it and press the
  inspector's Clean: Pengki looks for git repositories in it, asks, and moves
  it to the Trash, where Put Back can return it from. One that Pengki never
  cleans, like Xcode's Archives, says why and has no checkbox. If it only finds
  that out once it looks deeper, the folder stays and Pengki says why.

## What you cleaned

Cleaned, under Overview, shows how much you cleaned with the app in the last 7,
30 or 90 days: a bar for each day, or for each week of the 90, and under them
each cache's share. Point at a bar, or walk them with ← and →, and the
numbers are its own.

What you put back isn't counted, and what you moved to the Trash is, though it
takes up space until you empty it: Pengki doesn't know when you do. When it
couldn't tell all that went, the number says "At least" and a line under it
says why. It starts counting with your first clean, and what you clean from the
command line isn't in it yet.

## Also worth a look

Below the caches, the sidebar lists what else takes space, with sizes, and
flags what looks unused. "Flag as unused after" in Settings says when.

| Screen | What it shows | What you can remove |
|---|---|---|
| Biggest things | The biggest single things of every cache and every screen below, and what else is over 1 GB on your Mac, in one list | What its own screen lets you: the inspector's button shows it there, a cache's folder in that cache's list. What has no screen, such as a video, goes to the Trash from here, one at a time, after a question |
| Xcode versions | The Xcodes you have installed | View only |
| Simulator runtimes | The runtimes you have installed, like iOS 18.5 | One at a time, after a question |
| Simulators | Each simulator's runtime, state, size and last use | See below |
| Android Studio | Its versions, SDK, emulators and Gradle caches | View only |
| Worktrees | The git worktrees of the repositories in your project folders | One at a time, after a question that [names what you would lose](safety.md#your-code-stays) |
| Coding agents | What [coding agents and AI tools](coding-agents.md) keep | View only |

Cleaned doesn't count the runtimes, simulators and worktrees that you remove here.

**Biggest things.** After a scan it also looks for big files, folders and apps in
your home folder, `/Applications` and `/Library`. It only reads names, sizes and
dates. Without Full Disk Access it doesn't look in folders that macOS would ask
you about, such as Desktop and Documents, and says so. To include them, turn on
Full Disk Access for Pengki in System Settings > Privacy & Security. Then scan
again. None of these things is ever marked, cleaned or counted in a total.

Move to Trash in the inspector takes one of them. It asks first, and the question
says what to know: a program that has it open, a git repository in it, or a cloud it
goes from too. It always goes to the Trash, also when Move to Trash is off for
cleans. Put Back is then in its row and in the inspector until you quit Pengki. What
macOS won't let go has no button, and the inspector says why.

**Simulators.** Quit Simulator first. Then delete a shut-down simulator from its
inspector, or erase its apps, data and settings and keep the device. Either is
for good, and asks first. One you made long ago and never used is flagged too,
and so is one whose runtime is gone, with what removes it.

Xcode makes some simulators on its own, for SwiftUI previews and parallel
tests. They are listed apart, and Delete All removes every one that's shut
down and names the booted ones it leaves. Xcode makes new ones when it needs
them.

**Worktrees.** Pengki finds them wherever in your home folder they are, as long
as their repository is in a project folder. The build folders in them, such as
`.build` and `node_modules`, are with the caches above. You can remove any
worktree: if only it has something, such as changes you haven't committed,
Pengki names it, and moves the worktree to the Trash if you go on. Put Back,
above the list, returns it. They are listed by project, each by its branch, and
the menu beside Scan Again shows one project alone. One without a commit for a
while gets an orange flag, "committed 99 days ago".

## Menu bar

The menu bar item shows your free space, and keeps Pengki running after you
close the window. That lets it scan once a day, and tell you when DerivedData
has grown a lot. An orange dot in its ring means an update is waiting: open the
panel and choose Update Available…, or Install Update and Relaunch once it is
downloaded. No update window opens on its own.

Its panel shows your caches, as a ring and in a list. Mark the ones to clean,
and Clean says how much that is and moves it to the Trash, whatever the window's
Move to Trash says. The first time the three biggest are marked, and after that
your own choice. When Clean has to ask first, as with Xcode open, it says why
and asks in the window. Homebrew and simulators without a runtime have no checkbox,
since they are deleted for good: their rows open them in the window. A cache you
cleaned says so until the next scan, and opens in the window too.

Afterwards Put Back takes Clean's place, until you change a mark or Pengki scans
again. The space is free once you empty the Trash.

- **Only in the menu bar.** Turn off Show in Dock in Settings. Once its windows
  close, Pengki is in the menu bar only. Settings…, Check for Updates… and
  Quit are in the item's panel.
- **No menu bar item.** Turn off Show in menu bar in Settings.
- **After a restart.** With Open at login, Pengki starts in the menu bar
  without its window, and the daily scans carry on.

Settings also has your project folders, items to skip, when something counts
as unused, whether to clean to the Trash, a crunch with each bite
taken out of the chart, scanning on opening, and installing the command line tool.

## Shortcuts

| Shortcut | |
|---|---|
| ⌘R | Scan again, or stop the scan |
| ⌘1, ⌘2 | Show the ring, or the blocks |
| ⌥⌘I | Show or hide the inspector |
| ↑, ↓ | Move through a screen's list, the inspector following, or through the sidebar |
| ←, → | On Cleaned, go from one bar to the next |
| Tab | Move from the items to the inspector's lines |
| Space | Mark the item selected, or the line focused |

**Spotlight** has two of Pengki's actions: Scan opens the window and starts a
scan, and Get Reclaimable Space says how much the last scan found.

**VoiceOver** reads each item and inspector line of the Overview once, with its
actions, and **Increase Contrast** makes the charts and the muted text
stronger.

## What it cleans

The names in the first column are the ones `--skip` takes.

| Item | What | Where |
|---|---|---|
| `derived-data` | Xcode's build products, indexes and shared caches | `~/Library/Developer/Xcode/DerivedData`, or what Xcode made in its custom location inside home |
| `compile-cache` | Compilation caches Xcode builds share outside DerivedData | `~/Library/Caches/*/CompilationCache.noindex` |
| `simulators` | Simulators whose runtime is gone | removed by `xcrun simctl delete unavailable` |
| `device-installs` | Cached app installs for physical devices | the CoreDevice cache in `~/Library/Containers` |
| `device-support` | Device debug symbols, except the newest per device model | `~/Library/Developer/Xcode/<OS> DeviceSupport` |
| `swiftpm-cache` | SwiftPM's shared package clones | `~/Library/Caches/org.swift.swiftpm` |
| `source-packages` | Package checkouts and artifacts Xcode builds share | `~/Library/Caches/*/SourcePackages` with `checkouts`, `repositories` and `artifacts` |
| `swiftpm-builds` | `.build` folders next to a `Package.swift` | your project folders and worktrees |
| `xcode-builds` | `build` folders holding Xcode output, next to a project, workspace or package | your project folders and worktrees |
| `gradle-builds` | `build` folders next to a Gradle build file | your project folders and worktrees |
| `cocoapods-pods` | `Pods` folders next to a `Podfile.lock` | your project folders and worktrees |
| `cargo-builds` | `target` folders next to a `Cargo.toml` | your project folders and worktrees |
| `node-modules` | `node_modules` folders next to a `package.json` | your project folders and worktrees |
| `npm-cache` | npm's download cache | `~/.npm/_cacache`, `~/.npm/_npx` |
| `homebrew` | Old versions and downloads | removed by `brew cleanup --prune=all` |
| `tool-caches` | CocoaPods, Carthage, Sourcery, Playwright and JetBrains Toolbox caches; Playwright MCP's browser profiles stay | `~/Library/Caches` |

Project folders default to `~/Developer`, `~/Development`, `~/dev`,
`~/Documents/Workspace` and `~/Projects`; Settings changes them. A build
folder inside another one, like a `node_modules` in Gradle's `build` folder,
or inside a Python `.venv`, belongs to the folder around it and isn't listed
on its own.

The git worktrees of the repositories in them are searched too, such as the
hidden folders coding agents work in, wherever in your home folder they are but
`~/Library/Caches` and what Pengki cleans as Xcode's DerivedData: the default
folder, or in one you chose, only what Xcode clearly made. What is in those
[goes with the folder around it](safety.md#your-code-stays).
A build folder there counts once nothing in it has changed for two hours. Until
then a build may be running in it, so it is in no size, and cleaning the item,
or everything, leaves it. The app says on the item's row how much isn't counted
yet, and lists the folder with the item's others, with when it changed. Mark it
there and Pengki cleans it, after asking. `pengki` names it in a warning. The
worktree and its work stay.

## Command line

```bash
pengki                            # report only
pengki --run                      # clean the caches in the first list, after asking
pengki --skip homebrew,npm-cache --projects ~/Code:~/Work
pengki --json                     # the report as JSON, for scripts
pengki --help
pengki --version                  # the version and build, for a bug report
```

`pengki --run` scans again and deletes for good, with no Trash. It doesn't read
the app's settings, so say what to leave out with `--skip`. The report also
lists installed Xcodes, simulator runtimes and the git worktrees it found,
which `--run` never deletes, with the command that removes a runtime it flags
or a worktree that passes [the git checks](safety.md#your-code-stays).

`PENGKI_PROJECT_DIRS` and `PENGKI_APPLICATIONS_DIRS` set the project and
applications folders, and `NO_COLOR` turns colors off. The names from before
the rename, `DEVSWEEP_PROJECT_DIRS` and `DEVSWEEP_APPLICATIONS_DIRS`, still
work.

### For scripts and coding agents

`pengki --json` prints the report as JSON once the scan is done, and
nothing else on standard output. It only reports: with `--run` or `--yes`
it stops with an error. `--skip` and `--projects` work as they do without it.

```json
{
  "freeBytes" : 48318382080,
  "items" : [
    {
      "bytes" : 3221225472,
      "folders" : [
        {
          "bytes" : 3221225472,
          "path" : "/Users/you/Projects/Atlas/.build"
        }
      ],
      "id" : "swiftpm-builds",
      "lookedIn" : ".build next to a Package.swift, in project folders and worktrees",
      "name" : "SwiftPM .build folders",
      "sizeKnown" : true
    },
    {
      "bytes" : null,
      "folders" : [

      ],
      "id" : "homebrew",
      "lookedIn" : "brew cleanup --prune=all took too long to answer",
      "name" : "Homebrew old versions and downloads",
      "sizeKnown" : false
    }
  ],
  "projectFolders" : {
    "missing" : [

    ],
    "outsideHome" : [

    ],
    "searched" : [
      "/Users/you/Projects"
    ]
  },
  "totalBytes" : 3221225472,
  "totalKnown" : false,
  "version" : 1,
  "warnings" : [
    "Skipped ~/Projects/Mill/.build: it holds a git repository, checkout."
  ]
}
```

Every size is in bytes, and `null` when Pengki couldn't measure it, never 0.
Rely on `id`, the sizes, whether they are known, and the paths. `name`,
`lookedIn` and `warnings` are words for people, and can change at any time.

- `version`: the shape described here. New fields can come without a new
  version; a field that goes or means something else brings one.
- `projectFolders`: the folders searched for build folders, and those left
  out because they don't exist or lead outside your home folder.
- `items`: every item it looked at, in the order of the table above, with
  the `id` that `--skip` takes, its `name`, where it `lookedIn`, in words,
  the `bytes` cleaning it would free, and the `folders` that would go. When
  `sizeKnown` is false, some of it couldn't be measured and it holds at
  least `bytes`.
- `totalBytes`: what all the items hold together. When `totalKnown` is
  false, it is at least that.
- `freeBytes`: the free space, as Finder shows it.
- `warnings`: what the scan left out or couldn't read, and why, in words.

When it can't scan, as with an item `--skip` doesn't know, nothing goes to
standard output, the reason goes to standard error, and the exit status is 1.
Otherwise it is 0, whatever the scan couldn't measure.

### Let a coding agent ask

Claude Code and Codex can ask Pengki what takes up space. The app carries a
skill that has them run `pengki --json`, tell you what could go, and leave the
cleaning to you: it never runs `--run` or passes `--yes`.

Settings > Command Line lists the agents on your Mac under Coding agents, each
with Install. It links the skill into the agent's skills folder,
`~/.claude/skills/pengki` for Claude Code and `~/.agents/skills/pengki` for
Codex, so it updates with the app. As with the tool, it leaves alone a `pengki`
that's already there and isn't the app's, and Pengki Dev never takes Pengki's
link. If both agents' skills folders are one and the same, so is the link:
removing it for one removes it for both. If you move the app, the tab says the
link points to where it was, and Install links it again. If you rename it, the
tab says the link is broken but leaves it, since it could be another app's:
remove it, then Install.

The skill runs `pengki`, so install that too, in the same tab.

**If you set `CLAUDE_CONFIG_DIR`,** Claude Code reads that folder instead of
`~/.claude`, so Settings can say installed while that Claude Code has no
skill. Link it there by hand:

```bash
mkdir -p "$CLAUDE_CONFIG_DIR/skills"
ln -s /Applications/Pengki.app/Contents/Resources/skills/pengki "$CLAUDE_CONFIG_DIR/skills/pengki"
```

**To change the skill,** copy it under another name, for example with
`cp -RL ~/.claude/skills/pengki ~/.claude/skills/my-pengki`, and change the
`name` in its `SKILL.md` too. What Settings installs is a link into the app: an
edit there breaks the app's signature and is lost with the next update.

## Install and update

Pengki needs macOS 26 on a Mac with Apple silicon. On the
[releases page](https://github.com/JaviLorbada/pengki/releases),
`Pengki-<version>.zip` holds the app and `pengki-<version>-macos.zip` the
command line tool. Both are signed with Developer ID and notarized by Apple.
Move Pengki to Applications.

**With Homebrew**, one command installs the app and the command line tool:

```bash
brew install --cask javilorbada/tap/pengki
```

If Pengki is already in Applications, add `--adopt`, and Homebrew uses that app.
The app still updates itself. You don't need Install in Settings > Command Line,
but it does no harm: both links start the tool in the same app.

The app carries the command line tool too: Install in Settings > Command Line
links it into `~/.local/bin`, with no password, and says what to add to your
shell if Terminal doesn't find it there. A `pengki` already there that isn't
the app's stays as it is. Without the app, move the `pengki` in the tool's zip
to a folder on your `PATH`.

The app updates itself. On its second launch it asks whether it may look for
updates, every six hours; Check for Updates… in the Pengki menu looks right
away. Settings can also have it download and install them on its own. A tool
installed from Settings updates with the app. One from the zip doesn't update
itself: download its new zip.

**From DevSweep**, the name before 0.10.0: the app's file becomes Pengki.app
the first time the new version opens, and your settings and Open at login
carry over. In a folder your account can't change it keeps the old name, and
works the same. The command line tool was called `devsweep`; put `pengki` in
its place.

**From source:**

```bash
git clone https://github.com/JaviLorbada/pengki.git && cd pengki
make app                       # builds build/Pengki Dev.app
Scripts/install-cli.sh         # links pengki into ~/.local/bin
```

## Questions

**macOS asks whether Pengki may access data from other apps.** That's the
device install cache, which lives inside Apple's CoreDevice container. Allow
it to measure and clean that cache, or skip "Device install cache" in
Settings.

**Why does Pengki ask to quit Xcode?** Xcode writes to DerivedData and its
caches while it runs, so they wait until it quits. Xcode asks to save your
work first.

**Why does an installed Xcode show 4.0 GB when Finder says 9 GB?** Xcode's
files are stored compressed. Pengki counts the space they take on the disk, the
way `du` does.

## Uninstall

1. Quit Pengki, and move it to the Trash. If you installed it with Homebrew, run
   `brew uninstall --cask pengki` instead, which removes its link to the tool too.
2. Remove what it keeps: `~/Library/Application Support/Pengki`, the update
   check's cache in `~/Library/Caches/com.javilorbada.devsweep` and
   `~/Library/HTTPStorages/com.javilorbada.devsweep`, and its settings with
   `defaults delete com.javilorbada.devsweep`. The bundle id keeps the old
   name, so updates and settings carry over.

   If you used it as DevSweep, also remove
   `~/Library/Application Support/DevSweep/last-scan.json`. Only that file:
   other apps are called DevSweep too, and may keep theirs in that folder.
3. Remove the `pengki` tool: `~/.local/bin/pengki` if Settings installed it,
   or run `Scripts/install-cli.sh --uninstall` if you linked it from a
   checkout.
4. Remove the skill's links, `~/.claude/skills/pengki` and
   `~/.agents/skills/pengki`, if Settings installed them.

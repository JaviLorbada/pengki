# Architecture

One Swift package, three products:

| Target | What it is |
|---|---|
| `PengkiKit` | Scanning, measuring, the path policy, cleaning, the report. No AppKit except where a macOS API needs it (the Trash). |
| `pengki` | The command line tool on top of the kit. Run under the original script's name, `devclean`, it behaves as the bash script, byte for byte. |
| `PengkiApp` | The SwiftUI app: the window, Settings and the menu bar item. |

## The scan

`Engine` scans one home folder. `Engine.scan(_:)` returns an `AsyncStream<ScanEvent>`:
the project folders it searches, each item `started`, its `progress` and
`finished`, `done` with the total, and each `ScanListing` the config asks for:
the extras (installed Xcodes and simulator runtimes, and for the app every
simulator), the git worktrees and, for the app, what Android Studio and coding
agents keep.

Two runs send those events, both through a `ScanRun`. `SerialScan`, the
command line's, takes one item at a time in report order, then the listings
(`ScanOptions.report`). `ConcurrentScan`, the app's, takes four at a time: the
quick fixed folders first, then DerivedData and the compilation caches, which
count up as they go, then Homebrew and the project folder searches
(`ScanOptions.interactive`). The listings run alongside the items from the
start, so the Xcode versions, runtimes and simulators come within a second or
two, and the worktrees once the walk through the project folders ends.

The app's daily scan (`ScanOptions.daily`) is the same run at utility
priority, macOS's class for work no one is waiting for, so whatever else the
Mac is doing goes first. A Swift task hands its priority down to the tasks it
starts, but not to a queue, a thread or a tool, so each walk and each tool asks
`WorkQuality` for it as it starts. A tool passes it on to what it starts, as
brew does to git. Opening the window while the daily scan measures its items
shows that scan, at the priority it has, and so does opening it while the
listings load. Once the items are measured, a scan someone asks for replaces
what is left of it, at the usual priority.

`pengki` writes those events as they come, in `Report`'s words. With `--json`
it writes one `JSONReport`, a value whose fields
[the guide](guide.md#for-scripts-and-coding-agents) explains, once the scan
is done.

Each item has a `Scanner`: it lists the folders the item would delete, each
through the path policy, and measures them the way `du -sk` does. The same
walk keeps when each folder last changed, the newest modification time of
anything in it, folders included: npm dates the files it installs long ago,
but not the folders it installs into. What the scan lists without cleaning
has a `ListingScanner`, the same contract with a listing for a result.
`AgentScanner` measures what `AgentCatalog` lists;
[Coding agents](coding-agents.md) says what that is, and what Pengki never
touches.

The compilation caches and package checkouts Xcode builds share under
`~/Library/Caches` are items of their own. A cache inside the configured
DerivedData folder counts with DerivedData. In a custom location, which may
hold anything, `CustomDerivedData` picks what Xcode made: each of those
folders is one of the item's paths, and package checkouts count as their own
item. The other folders go in the result's `unrecognized`, never in its
paths, so they count in no size and no clean of DerivedData reaches them. The
app lists them in the inspector. `Engine.clean(_:of:told:)` takes one of them,
by itself and only to the Trash. Right before, it checks that the scan listed
the folder and that it is still a real one directly inside the scanned
location. Put Back returns it to `unrecognized`, never to the paths. That
location can be any folder, Xcode's own in the Library too, so
`ProtectedFolders` says which never go: anything in `~/Library` or in a hidden
folder of the home folder; one that is, holds or is inside an Xcode archive, an
Xcode, Android Studio, its SDK or an emulator; one it can't look all through,
since one of those could be there; and one that a repository above it tracks.
The scan looks two levels down and marks them with a `FolderProtection`; the
clean asks again, all the way down.
`Engine.check(_:)` finds every git repository in one, however deep, and notes
which folder it was, for the question before a clean. The scan doesn't, since
that walks the whole folder.
Cancelling its task stops the walk, and a search that was stopped, or that
couldn't read everything, answers `unknown`. The clean takes what the question
told and looks again: a folder that took the place of the one asked about
stays, one where a repository the question didn't name turned up does too,
and so does one where either answer was `unknown`.

The Trash goes by a path, so another folder can take that path after the
checks. A clean notes a folder's `FileID` before them and compares it with
what landed in the Trash (`Engine+Trash.swift`). Another one goes back and
counts as kept; when it can't, the warning says where in the Trash it is, or
was last. There is nothing to compare when the volume doesn't keep IDs, such as
exFAT, when the Trash is on another volume, or when the ID of what landed there
can't be read: the folder then counts as cleaned. Deleting for good has no such
check.

Put Back, the person's or a clean's own, has one way back, `Engine.putBack`.
It checks where the folder goes, then moves it with a rename that refuses a
symlink anywhere in the path and never replaces anything
(`FileManager+ExactMove.swift`), so a folder that turns into a link after the
checks leads it nowhere. The rename goes by name in the Trash too, so the
`FileID` is compared once more after it. Something else counts as not put back
and is in `PutBackOutcome.strays`, for the warning to say it is there. It stays:
moving it back would go by name once more, and could take what nobody checked.
To another volume, or on one without such a rename, such as exFAT, `FileManager`
does the move, and a link that appears right then is followed.
What couldn't go back is in the outcome with why, when that is sure: `replaced`,
with something new in its place, or `missing`, gone from the Trash.

`PathPolicy` is the safety rule in code: a path is acted on only when it is a
directory, not itself a symlink, and resolves strictly inside the resolved
home folder, checked when it is listed and again right before it goes.

`ProtectedHome` says whether a development build runs in the account's own
home folder. It refuses nothing. Every question before deleting for good adds
that this is a development build, in your own home folder: the clean's sheet,
the sheets that remove a runtime, a simulator or a worktree, and `pengki
--run`, which asks there even with `--yes`. The app also starts with Move to
Trash on, whatever was saved. `Engine` asks it once, as it is made, and keeps
the answer as `developmentNote`. The home comes from the user database, not
from `HOME`, and is compared as a folder on the disk, not as text. A fake home
is one that is neither that folder, nor around it, nor inside it; when that
can't be told, it's protected. A development build is a debug one, Pengki Dev,
or the tool inside it; for the app, anything but the one packaged for release.

Build folders in projects have three more checks. `GitTracking` lists one
only when git provably tracks nothing in it. `RepositorySearch` keeps one
that holds a git repository, a `.git` of any kind at any depth, since the
project's repository ignores the folder and can't see that clone's edits or
commits. In a `.build` or an Xcode `build` folder, the clones SwiftPM makes
as it resolves packages, and Xcode through it, don't count: each sits in a
`checkouts` folder next to the `repositories` it was cloned from, at any
depth, and resolving the packages clones it again. `PackageClones` tells
them from what someone made in one, such as a worktree, which counts. So does
a clone with a worktree elsewhere, since it has that one's history. The same
search keeps one that holds an Xcode archive, a folder named `*.xcarchive`: it
may be the only copy of a build that shipped. The search runs inside the
measurer's walk, so a scan walks no folder twice.
`pengki` leaves a kept folder out with a warning; the app's scan lists it
with the others, flagged in the result's `kept`
(`ScanConfig.listsKeptFolders`), and warns at its row. One with an archive the
app gets in `ItemResult.uncounted`, as below. One is left out in both when the
walk couldn't read it whole, for lack of permission or a path too long for
macOS: it may hold either (`KeepReasons.sawAll`). Something gone by the time the
walk gets to it doesn't count.
A clean asks all three again right before each build folder goes
(`ProjectBuildScanner.reasonToKeep`), since a scan can be hours old, and skips
one with a new answer, with a warning. In a folder the scan already flagged, a
repository isn't a new answer, nor are the archives it named (`XcodeArchive`, by
path, by the day in its `Info.plist` and by which folder it is on the disk,
since not every archive says its day); the others are, such as files git tracks
by then. It also asks what makes the folder a build folder, such as the
`Podfile.lock` next to it. Only the second try at a delete that stopped halfway
doesn't ask, since what shows that Xcode wrote a `build` is inside it and may
have gone first. The search is a walk of its own, about a second for 250,000 files and
folders. Under the script's name there is no search and no second question, as
[parity.md](parity.md) says.

The two shared caches of package clones, Xcode's `SourcePackages` and SwiftPM's
own, are kept in the same way while a clone in them has the commits of a git
worktree (`PackageCacheScanner`). Git keeps something in the clone for each
worktree made from it, with where that one is, so `CloneWorktrees` needs no
walk: it lists `worktrees` in each bare clone, each checkout and its submodules,
and a clean does again. A worktree the scan already named isn't a new answer
there; another one is, and so is a part it can no longer read. One that is gone
still counts, since it may only have moved, until `git worktree prune`.

Each folder in DerivedData is asked the same, since a project's has clones of its
own. While none has to stay, DerivedData goes as one folder. Once one does, each
other folder goes on its own, as in a custom location. When one got its worktree
since the scan, the clean takes DerivedData part by part instead
(`Engine.cleanAroundKept`), and `CleanOutcome.parts` says which folders were whose,
so the rest can be put back.

A build folder in a worktree outside the project folders, where a coding agent
may be building, has two checks more (`ItemResult.worktrees` tells which those
are). The same search sees whether anything in it changed in the last two hours
(`QuietTime`, `RecentChanges`). A running build writes in its folder, but at any
depth, and tools give what they write old dates. So every entry counts, by its
status change time, which macOS sets and no tool can set back. The folder itself
goes by its modification date, since Put Back changes the other.

`pengki` leaves such a folder out with a warning. The app gets it in
`ItemResult.uncounted`, with its size and its last change: it isn't among
`paths` and counts in no size, so whatever cleans the item, or everything, can't
take it. Only a clean of that one `ItemPart` does, which someone picked, and
`CleaningModel` always asks first (`RecentNote`). A folder with an archive goes
the same way (`ArchiveNote`), and `Engine` moves it to the Trash whatever the
mode; when the others are deleted, `CleaningModel` cleans it apart from them, so
Put Back can return it. Before the question about one that changed, it looks for
a program with a file open in the folder (`OpenFilesReading`), to name it.
Finding none proves nothing, so the question then only says what may be. A clean
asks the rest again, once the manifest is seen to be there, and keeps a folder
that was settled at the scan and changed since. It never tries one in a worktree
twice: what held it up may be a build.

Deleting for good reports all the bytes that went and, apart, those the item's
size had (`DeleteProgress`). The row's circle fills with the first; its size, the
ring's total and the bites go by the second, whichever folder goes first. While
such a folder is left, a clean of the whole item ends as one of its parts
(`PartsCleanOutcome`), so it stays listed, to pick without a new scan.

`ProjectSearch` finds every name it looks for in one walk through the
project folders, which keeps out of every build folder. Under the script's
name, whose search goes inside `.build` and `target`, each name takes a walk
of its own. It hands each folder over as it finds it, so git is asked and the
folder measured while the walk goes on, and sorts the result once all are in.
The walk stops only once every item waiting on it has stopped.

As pengki the walk also keeps every `.git` it passes, so the worktree listing
reads its repositories from it instead of walking the folders again. The
listing asks git about the repositories and linked worktrees among them, none
inside another, and none inside a build folder, where a repository is a
build's own checkout. It doesn't start git for one whose `.git` holds no
`worktrees`, as most don't (`RepositoryFolder`), and asks whenever it can't
be sure. Git runs without variables such as `GIT_DIR` here, and for a removal,
or it would answer for the repository they name.

The listing and the search for build folders share git's answer
(`SharedAnswer`). `WorktreeSearch` is a second `ProjectSearch`, through the
worktrees no project folder holds, once the first has ended. It leaves out
those in DerivedData, which go with it, and in `~/Library/Caches`, where other
items take whole folders, and goes through one inside another only once. It
keeps out of a project folder inside a worktree, of what DerivedData's item has
there, and of a build folder around either. All this is so that nothing counts
twice. Either search goes through a linked worktree called `build`, or like any
other build folder, instead of listing it: its `.git` file tells, by the path
it names or the `commondir` there (`RepositoryFolder.isLinkedWorktree`), and a
clean asks that again. One whose `.git` can't be read stays. A warning says so,
or that folders may be missing, and the items' sizes aren't known, when:

- git can't list a repository's worktrees. Git also answers for the repository
  above when it can't use a `.git`, and leaves out a worktree whose `gitdir` it
  can't read, without a word (`RepositoryFolder.mayHideLinkedWorktrees`).
- a worktree can't lead to its repository.
- a worktree the search would go through, or a folder in it, can't be opened.
  Git tells a closed worktree no differently from one that is gone.

A read in a folder macOS guards, like ~/Documents, can wait on macOS's
access prompt, and can't be interrupted. So each root's walk runs on a
thread of its own (`DetachedWalk`), off the few threads Swift concurrency
and GCD share, and the search gives it a minute
(`ScanConfig.projectSearchTimeLimit`). Then it keeps what was found, goes on
to the next root, and warns which folder the walk was reading and where to
allow access. Should the read ever return, the walk stops at its next entry.
A folder macOS refused, its errno `EPERM`, gets a warning too
(`ScanConfig.explainsGuardedFolders`). Either way every item the walk
searches for says its size isn't known (`ItemResult.sizeKnown`), since there
may be more than it found. The walk is a `FolderWalking`, so the tests fake a
folder that never answers. On the disk it is `FolderTree`, which reads names
and stats only folders and `.git`: the search needs no file's size, where the
measurer's walk, `FileTree`, stats them all.

Homebrew measures its own leftovers: `HomebrewScanner` reads what
`brew cleanup --prune=all --dry-run` says it would free. The dry run and the
clean both run with `HOMEBREW_NO_AUTOREMOVE=1`, so neither counts nor removes
the dependencies nothing uses (`Tools.live`). brew can wait
forever, as git under it does when its config links to a folder macOS asks
permission for, so a scan gives the dry run a minute
(`ScanConfig.homebrewTimeLimit`), and then the row's size is unknown.

The runner stops brew then, and any tool a scan runs when the scan is
cancelled: they only read, so nothing is left half done. It ends the tool's
process group, so the ruby and git brew started end too: SIGTERM, so git can
remove its lock files, then SIGKILL a second later. A tool counts as stopped
only once its whole group has ended or been sent the SIGKILL: the tool exiting
isn't enough, since what it started can outlive it. The app waits for the tools
still being stopped (`Tools.stopping`) as it quits, since the SIGKILL comes
from its own process. What a clean runs is never stopped halfway, and has no
time limit.

A folder with another disk mounted in it is kept whole (`MountedDisks`). macOS
lists its mount points without asking any disk, so the check walks nothing: the
scan leaves such a folder out with a warning before it measures it, and a clean
asks again as the last thing before each folder goes, to the Trash too, since
the mounted disk would move along with the folder. Git empties a disk mounted
in a worktree, so one with a disk in it is kept as well, and the sheet that
asked says so instead of showing git's command.
What simctl and brew remove themselves isn't looked at.

A worktree is removed only when someone asks, and only as they were told.
`Engine.loss(of:)` reads what only it holds: changes, files git ignores,
commits on no branch, submodules, a lock and other disks (`WorktreeLoss`), and
the Xcode archives and git repositories in the build folders git ignores
(`IgnoredFinds`).
The scan names the first of each, in the walk that measures the worktree.
`Engine.removeWorktree` reads it again right before, and hands back what is new
instead of going on. Nobody can accept to lose a disk mounted in it. Before the
folder moves to the Trash, after git got it ready, it reads all that once more.
Something may still write in the moment left: that goes along, unsaid, and is in
the Trash, or in git's record for a commit. One with nothing to lose
goes with `git worktree remove`. Any other goes to the Trash whole, because
git's `--force` deletes it for good.
Git keeps its record of a worktree whose folder is gone for about three months,
so moving the folder back makes it a worktree again, with what was staged;
`git worktree repair` can't, once git has forgotten it. Meanwhile git runs a few
commands around it (`GitWorktreeChange`): a branch `pengki-<name>` keeps commits
no other branch has, the branch it was on is free for another folder, and its
lock is off. That branch stays taken when git couldn't give it back: with an
index it can't write, a conflict, or a merge, cherry-pick, revert or `git am` not
done. `Engine.putBack` undoes them, or says that git didn't; a branch that moved
on meanwhile is left alone, as taking it would change the files.

Deleting for good goes through `TreeRemover`, about twice as fast as
`FileManager` on a DerivedData folder: four threads share the walk, and each
directory's files go in the order of their inode numbers, which APFS
removes fastest. Every step starts from the folder's parent, opened once,
and refuses a symlink anywhere along the path (`O_NOFOLLOW_ANY`), so the
walk can't be led out of the folder. Nor does it enter a directory on another
device, should a disk be mounted there after that check: its files stay, and
the warning says why the folder couldn't go. `getattrlistbulk` lists directories with
each file's size and hard links, for the progress: a file counts once its last
link goes. Whatever it can't remove, `FileManager`
tries again; when it can't either, the walk's first errno says why, in the
outcome's `reasons` and the unified log, the path private and the errno
public. A clean tries each folder that couldn't go once more after the
item's others (`ScanConfig.retriesFailedRemovals`), and the warning about one
that still couldn't says why in plain words, `Errno.explanation`
(`ScanConfig.explainsFailedRemovals`).

`CleanedFile` is the record of what was cleaned in the last 90 days:
`cleaned.jsonl`, beside the last scan. It has a `CleanedLine` for each clean that
took something and each one put back, so a Put Back can add several:

```json
{"atLeast":false,"by":"app","date":"2026-12-29T21:14:03Z","item":"npm-cache","kilobytes":2048,"to":"trash","version":1}
{"atLeast":false,"by":"app","date":"2026-12-29T21:20:41Z","item":"npm-cache","kilobytes":2048,"putBack":"2026-12-29T21:14:03Z","to":"trash","version":1}
```

`item` is the item's name, or `large-thing` for a big thing in none, moved on its
own. `to` is `trash` or `for-good`, and `by` is `app` or `tool`. A line without
`kilobytes` is of an unknown size, and with `atLeast` there may be more. A Put
Back has the date of its clean in `putBack`, and counts on that day
(`CleanedLine.counted`): counted on its own, a week could have more put back
than cleaned. The app and the tool may write at once, so each only adds at the
end, and `CleanedFile` holds the folder's lock while it adds a line and drops
the old ones, all but the last: `CleanedHistory.began` tells days before the
record from days with nothing cleaned. The reader gets a `CleanedHistory`, which
also says how many lines are broken or a newer Pengki's. Those have no date to go
by, so each stays until a line added after it is over 90 days old.

In code, a scan and a clean read like this:

```swift
let engine = try Engine(config: ScanConfig.fromEnvironment(environment),
                        dependencies: .live(environment: environment))
for await event in engine.scan() { ... }   // projectFolders, started, progress, warning,
                                           // finished, done, extras, worktrees
let outcome = await engine.clean(result, mode: .trash)   // or .delete, with
                                                         // { bytes in } for progress
let restored = await engine.putBack(outcome)
```

## What else is big

`LargeThingsSearch` looks for what Pengki doesn't know: big files, apps and
folders in the home folder, `/Applications` and `/Library`. `LargeThingsModel`
asks `Engine.largeThings(besides:)` for it once Biggest things shows, a scan is
done and every screen's list is in, and keeps it for that list. It is no part of a scan, and only
reads names, sizes and dates. What it finds is never an `Item`, so no clean, no
mark and no total can hold it.

- One walk for each root adds up a tree of only the big folders and files
  (`SizedTree`), so a home of millions of files takes little memory. Hard links
  count once. Other disks don't count, nor does what iCloud keeps on its servers:
  `LocalTree` tells macOS not to download it.
- It leaves out the folders that Pengki lists already, so nothing counts twice. A
  thing says when its size leaves something out.
- `LargeThingsChoice` picks the rows, none inside another. A person's folder gives
  way to its insides when at most four of them take 80% of it. An app's data is one
  row, by the app's own folder, unless it is something with a name of its own, such
  as a virtual machine. It never opens up libraries, apps and Mail.
- Without Full Disk Access it keeps out of the folders that macOS asks about
  (`LargeThingsPlaces.isGuarded`). It names them in `LargeThings.missed`, with those
  that macOS refused.
- `CloudFolder` says which cloud keeps a thing too, as it goes from there as well.
- `LargeThingLook` goes all through one thing, for a question to say what goes with
  it: its whole size, and the git repositories and Xcode archives in it. It also says
  when there was a part that Pengki couldn't see, or another disk mounted in it.
- `LargeThingProtection` is its own policy, apart from `PathPolicy`. Only what is in
  the home folder or an applications folder can go. What macOS keeps and what only an
  administrator can move have to stay. So do the folders that macOS and apps expect, the
  Trash, a repository's `.git` on its own, other disks, and a thing that macOS gives no
  answer about. What someone may lose is no reason to refuse. A program that has the
  thing open isn't either, nor is a part that Pengki can't read, or all of it: the
  question says so, and the person decides. `Engine.check(_:)` asks all of this.
- `Engine.moveToTrash(_:told:)` moves the one thing that someone said yes to, and only
  to the Trash. It asks everything again right before. When there is something that the
  question didn't say, the thing stays, and `LargeThingRemoval.changed` has what is
  there now, for a new question. `Engine.putBack(moved:)` returns it.

## Seams

Everything with a side effect sits behind a protocol, so tests run it fake.
The kit's public entry points, `Engine.init(config:dependencies:)` and
`CommandLineSession.run(_:environment:dependencies:terminal:)`, take one
`Dependencies` value:

| Seam | Protocol | Live | In tests |
|---|---|---|---|
| Processes: simctl, brew, defaults, xcode-select, git | `SimctlClient`, `BrewClient`, `XcodeDefaultsReading`, `XcodeSelectReading`, `GitClient`, over `ProcessRunning` | Found through `PATH` | `FakeTools` records calls and answers |
| Spotlight's last-used dates | `LastUsedDateReading` | `SpotlightLastUsedDates` | A dictionary |
| Running apps | `RunningAppsChecking` | `PgrepRunningApps`; the app's `WorkspaceRunningApps` | A set |
| The files programs have open | `OpenFilesReading` | `LiveOpenFiles` | None, or a dictionary behind `ScanRows` |
| The Trash | `TrashService` | `SystemTrash` | `FolderTrash`, a folder inside the temp home |
| Files: list, attributes, read, remove | `FileSystemAccess` | `LiveFileSystem` | The temp folder itself, or a recording fake |
| Mounted disks | `MountPointsReading` | `SystemMountPoints`, through `getfsstat` | `FakeMounts`, the mount points a test names |
| The time | `WallClock` | `SystemClock` | `FixedClock` |
| The home a development build protects | `ProtectedHome`, a value | The account's own, or none in a released build | A fake home in its place |

`Dependencies.live(environment:)` builds the real one, and the app's
`Dependencies(app:runningApps:)` the same with `WorkspaceRunningApps` and, in
a debug build, a `FolderTrash` when `PENGKI_TRASH_FOLDER` names one.
`Tools.unavailable` is a machine with none of the tools, which the app's tests
use. The path policy and the `du`-style measurer stay on the real disk on
purpose: they are the safety rule and the numbers the report must match, and
each test runs them on its own temp folder.

The app adds its own:

| Seam | Protocol | Live | In tests |
|---|---|---|---|
| Preferences | `PreferencesStore` | `UserDefaults.standard` | `InMemoryPreferencesStore` |
| The last scan | `ScanMemoryStore` (kit) | `ScanStore`, a JSON file in Application Support | `InMemoryScanStore`, or the file in a temp home |
| What was cleaned | `CleanedStore` (kit) | `CleanedFile`, a file of JSON lines beside the last scan | `FakeCleanedRecord`, which keeps the lines, refuses them or never answers, or the file in a temp home |
| Notifications | `NotificationPoster` | `UserNotificationPoster` | `SilentNotificationPoster`, or `RecordingPoster`, which keeps the titles |
| Quitting Xcode and Simulator | `AppQuitting` | `WorkspaceAppQuitter`, as choosing Quit would | `FakeDeveloperApps`, which also says what runs |
| Opening a page in the browser | `LinkOpening` | `WorkspaceLinkOpener`, the default browser | `RecordingLinkOpener`, which keeps the links |
| Revealing a folder in Finder | `FileRevealing` | `WorkspaceFileRevealer`: Finder, one window on the folder that holds it, with it selected | `RecordingFileRevealer`, which keeps the paths |
| Which app keeps a folder in Library | `AppFinding` | `WorkspaceAppFinder`, by the folder's bundle id or name | `FakeAppFinder`, the apps a test names |
| Copying a folder's path | `TextCopying` | `GeneralPasteboard`, the one Copy and Paste use | `RecordingPasteboard`, which keeps the text |
| Updates | `AppUpdating` | `SparkleUpdater`, in a build with a feed; none in a development build | None, or `FakeUpdater`; screenshots use `StandInUpdater`, which checks nothing |
| The Dock icon | `DockIconShowing` | `ActivationPolicyDockIcon`, the app's activation policy | `FakeDockIcon`, which keeps what was asked |
| Bringing the app to the front, quitting it | `AppActivating` | `ApplicationActivator`, through `NSApplication` | `FakeActivator`, which keeps what was asked |
| Asking about quitting during a clean | `QuitAsking` | `QuitAlert`, an alert of its own, since the window may be closed | `FakeQuitAsker`, which a test answers |
| Changes of Space | `ActiveSpaceObserving` | `WorkspaceActiveSpace`, the workspace's message after each change | `FakeActiveSpace`, which a test changes |
| The trackpad's ticks | `TrackpadTicking` | `HapticTrackpad`, through `NSHapticFeedbackManager` | `FakeTrackpad`, which counts them |
| The crunch of a bite | `CrunchPlaying` | `SystemCrunch`, through System Sound Services | `FakeCrunch`, which counts the plays |
| Opening at login | `LoginItemRegistering` | `MainAppLoginItem`, `SMAppService.mainApp` | `FakeLoginItem`, which keeps what was asked |
| Renaming the app's own file, and opening the renamed copy | `AppBundleMoving` | `InstalledAppBundle`: `FileManager`, and a shell that opens the renamed copy once this one quits, in the background (`open -g`) at login | `FakeAppBundle`, which moves folders in a temp folder and keeps the relaunches |
| Linking the command line tool into `~/.local/bin`, or the skill into a coding agent's skills folder | `AppLinking` | `AppLink`, a link to the part inside this copy of the app, replacing nothing that isn't its own | `FakeAppLink`, which keeps what was asked; `AppLink`'s own tests link inside a temp home |
| Finding the coding agents on this Mac | `SkillLinking` | `AgentSkillLinks`: an agent whose own folder is in the home folder, and an `AppLink` to the skill for each | `FakeSkillLinks`, the agents a test names, with a `FakeAppLink` each |

## The app

The kit is the domain and the data: its model types are the entities,
`Engine`'s methods the use cases, the scanners, `PathPolicy` and the cleaner
the rules, and `Dependencies` the ports, live or fake. The app is MVVM on
Observation, in four kinds of piece:

- **Shared models** hold what several screens read, once.
- **View models**, one per screen, hold what that screen owns.
- **Plain values** work out the numbers and the words, with nothing to observe.
- **`AppCoordinator`** builds them all and wires one model's events to the others.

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

Arrows point the way calls go; state comes back up through Observation. Only
shared models call the kit. No view reads the coordinator: the scenes put its
models in the environment with `environment(models:)`, and each view takes
only those it reads. Rows, cells and ring segments take plain values. Some
view models also call app seams of their own: Reveal in Finder and Copy Path,
bringing the app forward, and opening at login.

| Type | What it owns | Who uses it |
|---|---|---|
| `WindowViewModel` | The screen on show, where each cache is one, the overview with only its items; Ring or Blocks; whether the inspector shows and where: docked, or floating once the window is too narrow; the sheet that lists a notice in full; and the window asked to open from outside it, which the window's scene opens. | Sidebar, header, the View menu, the window's scene |
| `OverviewViewModel` | The rows on show, all or one cache's, and what Settings leaves out of it; the selected item, always one of them, and the part of it opened from the biggest things; opening a cache from the charts; the list's order (kept in `Preferences` for the next launch), the status line, the Clean buttons, Put Back, how much can be put back from before the last scan and going to the last item cleaned, Reveal in Finder, one folder at a time, and Copy Path. | Ring, Blocks, items list, inspector, Overview footer |
| `RingBitesViewModel` | What the ring's bites are felt and heard as: a tick of the trackpad each and, turned on in Settings, a crunch, spaced out when a fast clean takes many at once, and only in the window in front. | The ring's bites, as each goes in; Settings > General |
| `KeptFoldersViewModel` | The folders a scan kept for a git repository or a worktree's commits: the warning under their row, the inspector's list of them, and ticking one to clean it. | Items list, the inspector's Kept list |
| `UnrecognizedFoldersViewModel` | The folders in a custom DerivedData location that Xcode didn't clearly make: their names and places, ticking one to clean it, and revealing one in Finder. | The inspector's Not made by Xcode list |
| `XcodesViewModel` | The selected Xcode, the screen's subtitle, and Reveal in Finder. | Xcode versions |
| `RuntimesViewModel` | The selected runtime, its removal sheet, the subtitle. | Simulator runtimes |
| `SimulatorsViewModel` | The selected simulator and its delete or erase sheet, and the sheet that deletes all the previews and tests ones; the ones Xcode and Simulator show, apart from those Xcode made for previews and tests; the subtitle and what each card says. | Simulators |
| `WorktreesViewModel` | The worktrees by project (`WorktreeProjects`) and the only one shown, the selected worktree, the question before it goes (an alert, or a sheet when there is more to name), those moved to the Trash and Put Back, the subtitle, the git command, how long without a commit flags one, and Reveal in Finder. | Worktrees |
| `AndroidViewModel` | A selection for each Android screen, their lists and subtitles, and Reveal in Finder. | The three Android screens |
| `AgentsViewModel` | The coding agent on show, the part selected on each one's screen, the subtitle. | A coding agent's screen |
| `BiggestThingsViewModel` | The biggest single things of every screen, and what else is big on the Mac, in one list, all of them or those flagged as unused; the one selected, and opening it on its own screen, where it is cleaned, or in Finder; when to look for what else is big; and, through `BigThingRemoval`, moving one that has no screen to the Trash. | Biggest things |
| `CleanedViewModel` | How many days the Cleaned screen looks back, what `CleanedSummary` says of them, and the bar of its chart pointed at. | Cleaned |
| `MenuBarViewModel` | The caches with their ticks and what is left of each, what a clean eats of the ring, what Clean says it takes, moving that to the Trash or handing it to the window to ask first, Put Back, and opening one there; an update that waits, whether Scan Now shows and can start, Check for Updates…, bringing the app to the front once the window, Settings or About opens, Quit, and closing the panel when the active Space changes. | The menu bar item and its panel |
| `SettingsViewModel` | Open at login: the login item's status, read again whenever Settings shows since macOS keeps it, turning it on or off, Login Items when it waits on approval, and why a change failed. | Settings > General |
| `CommandLineToolViewModel` | Whether `~/.local/bin/pengki` is this app's link, and each coding agent's link to the skill, read again whenever Settings shows; installing and removing them, and why a change failed. | Settings > Command Line |
| `BigThingRemoval` | `BiggestThingsViewModel`'s part for one big thing that no other screen lists: whether it can go, the question about it, what Pengki is doing with it, why one stayed, and Put Back. | Biggest things |
| `Removal` | One removal sheet's state: what is waiting, whether it runs, why it failed. | Runtimes, Simulators, Worktrees |
| `ScanModel` | The rows, one per item, and the scan that fills them; the listings, the free space, and the last scan kept for the next launch. Only it changes the rows. Scanning, cleaning and removing a listing each require the others to be idle. Scan Again while the listings still load replaces the scan: what is left of the old one is cancelled, and only the latest scan changes the model. | Every screen, the menu bar, `CleaningModel` |
| `LastScan` | `ScanModel`'s part for the last scan, kept for the next launch: its results once every item was measured, and the extras listed again after a removal. | `ScanModel` only |
| `CleaningModel` | A clean from the question to the end: quitting Xcode, confirming, the Trash or deleting, Put Back, cleaning parts, this session's totals, the notices. | Overview footer, items list, inspector, the window's alerts and the clean's sheet |
| `CleanedModel` | The record of what was cleaned, read again after each line the app writes through it; whether it can't be read, and what couldn't be written. | `CleanedViewModel`; `RecordingCleaner`, to write |
| `UnrecognizedCleaning` | `CleaningModel`'s part for the folders Xcode didn't make: the search before the question, moving them to the Trash, Put Back. | `CleaningModel` only |
| `EarlierCleans` | `CleaningModel`'s part for what was cleaned before the last scan: each clean, until it is put back or the app quits, and which item was cleaned last. Its sizes are of an older scan, so they never go into a row; the item is measured again instead. | `CleaningModel` only |
| `CleanRun` | `CleaningModel`'s part for how far a clean is, and whether it stops after the item it is on because the app is quitting. | `CleaningModel` only |
| `QuitModel` | Whether the app can quit. At once with nothing running. A scan is stopped first, two seconds at most. Within the same two seconds, the app waits until the record has what a clean took. A clean is asked about: finish the item it is on, quit now, or cancel; no other item starts, unless it's cancelled. Logging out, restarting and shutting down ask nothing: no other item starts, and the app goes within two seconds. | The app delegate |
| `MarksModel` | What is ticked: items, parts, and folders Xcode didn't make; a scan ticks nothing. An item measured again, as something it lists moved, loses the ticks of what it doesn't list any more. The ticked rows, Mark all and Mark none are of one cache or of all; each caller says which. | Items list, inspector, `CleaningModel` |
| `RunningAppsModel` | Whether Xcode and Simulator are open, and quitting them. | `CleaningModel`, `SimulatorsViewModel`, the status line |
| `LargeThingsModel` | What else is big, as the kit finds it once after each scan, and the folders it couldn't look in; moving one of them to the Trash and back, and where each one in the Trash is until the app quits. Nothing in it is ever marked, cleaned or counted as reclaimable. | `BiggestThingsViewModel` |
| `UpdatesModel` | Whether the build updates itself, Check for Updates…, the automatic checks, as Sparkle keeps them, and an update the automatic check found waiting. | The app menu, Settings, the menu bar |
| `DockModel` | Whether the app is in the Dock and the app switcher: which of the window and Settings are open, whether launching opened the window (not at login), and the two settings `DockIcon` decides it from. | The scenes, as the window and Settings open and close; the coordinator, as launching finishes |
| `AppRenameModel` | A copy updated from DevSweep, still called `DevSweep.app`: renaming it to `Pengki.app` in its folder and opening the renamed copy, or leaving it for a later launch when it can't; turning Open at login back on in the renamed copy if macOS lost it; a renamed copy opened in place of a launch at login launching as at login, its window closed until launching finishes. | The coordinator, as launching finishes; the window's scene, for whether it opens at launch |
| `Tally` | Row order, totals, each family's share, the ring's weights, and while a clean runs, the segments it eats. | `ScanModel`, the charts, the sidebar |
| `StatusText` | The status lines, the subtitles' words, "3 minutes ago". | The view models, the menu bar |
| `SessionTotals` | What this session moved to the Trash and deleted, less what came back. | `CleaningModel` |
| `CleanPrompt` | The questions' titles and names, by name up to three and by count past that, and why Xcode has to quit. | `CleaningModel`, the window's alerts, `CleanQuestion` |
| `CleanQuestion` | What the question before a clean says: where it goes, a line for each cost with its items and size, and what needs care. | The clean's sheet |
| `AppCoordinator` | Builds everything; wires a scan's start to the marks, and its end to the selection and the growth check; selects one of the biggest things opened on its own screen; the scan as the window opens, when `scanOnLaunch` is on, unless this launch has a whole one less than an hour old (`ScanSchedule`) of what Settings asks for now, or a clean runs or waits for an answer (`canAsk`); the half-minute tick and the daily scan, a day after the last one even across a restart, which waits while a clean runs or waits on an answer; and what launching does: renaming a copy still called DevSweep.app first, then the app to the front, or, at login, left in the background. | The app's scenes and menus, the app delegate |

State is `private(set)`. What a view binds stays settable (the screen, the
chart, the Trash toggle, an open sheet); everything else changes through a
method named for what it does: `select(_:)`, `askToRemove(_:)`,
`requestClean(_:)`.

### Protocols

The models and view models take each other through protocols, each named for
what its user reads and no more, and the App Intents take them the same way.
`ScanResults`, `Navigation` and `Scanning` are `Sendable` for the intents,
which aren't on the main actor. Only `AppCoordinator` names the classes, and
hands each model the real ones. A test hands the model fakes instead, so a
view model's test needs no scan.

| Protocol | What it gives | Who conforms | Who takes it |
|---|---|---|---|
| `ScanResults` | The tally, the facts the status lines are written from, whether a clean holds the rows, and paths with a `~`. | `ScanModel` | `OverviewViewModel`, `MarksModel`, `KeptFoldersViewModel`, `UnrecognizedFoldersViewModel`, `BiggestThingsViewModel`, `CleanedViewModel`, `MenuBarViewModel`, `ReclaimableSpaceIntent` |
| `Listings` | The Xcodes, runtimes, simulators, worktrees, Android and coding agents lists; removing one runtime, simulator or worktree, what a worktree would lose and putting it back, erasing a simulator, and deleting several. | `ScanModel` | The Xcodes, runtimes, simulators, worktrees, Android, agents and biggest things view models |
| `ScanRows` | The rows as a clean changes them, the lock that hands over the `Cleaner` when scanning, cleaning and listing removal are idle, the search of a folder Xcode didn't make for a git repository, and the programs at work in a folder. | `ScanModel` | `CleaningModel` |
| `Cleaner` | Cleaning an item, some of its parts or a folder Xcode didn't make, and Put Back. | `RecordingCleaner`, around the kit's `Engine` | `CleaningModel`, only from `ScanRows.beginCleaning()` |
| `Marking` | The ticked parts and folders Xcode didn't make, ticking or toggling one, whether they can be ticked while a scan or a clean runs, and clearing what was cleaned. | `MarksModel` | `CleaningModel`, `KeptFoldersViewModel`, `UnrecognizedFoldersViewModel` |
| `RunningApps` | Whether Xcode and Simulator are open, and quitting them. | `RunningAppsModel` | `CleaningModel`, `OverviewViewModel`, `SimulatorsViewModel`, `BiggestThingsViewModel`, `MenuBarViewModel` |
| `Cleaning` | Asking to clean items or an item's ticked parts, Put Back, and what can be put back from before the last scan. | `CleaningModel` | `OverviewViewModel` |
| `PanelCleaning` | Moving items to the Trash from the menu bar panel without a question, asking about them in the window, whether it can ask now, how much of them is in the Trash, and putting them back. | `CleaningModel` | `MenuBarViewModel` |
| `CleaningTotals` | What this session moved to the Trash and deleted. | `CleaningModel` | `OverviewViewModel` |
| `CleanStopping` | How far a clean is, stopping it after the item it is on, and letting it go on. | `CleaningModel` | `QuitModel` |
| `ScanStopping` | Whether a scan runs, and stopping it with its tools. | `ScanModel` | `QuitModel` |
| `RecordWriting` | Whether the app still writes down what a clean or a Put Back changed, or still moves a big thing to write down. | `ScanModel` | `QuitModel` |
| `CleanedReading` | The record of what was cleaned, whether it can't be read, what couldn't be written, and reading it again. | `CleanedModel` | `CleanedViewModel` |
| `Navigation` | The screen on show, showing another, and opening the window on one from outside it. | `WindowViewModel` | `OverviewViewModel`, `AndroidViewModel`, `AgentsViewModel`, `BiggestThingsViewModel`, `MenuBarViewModel`, `ScanIntent` |
| `Scanning` | Whether a scan runs, whether the window's scan control is available, and starting a scan. | `ScanModel` | `MenuBarViewModel`, `ScanIntent` |
| `LargeThingsFinding` | What else is big, how far the look for it is, the folders it couldn't look in, and starting a look. | `LargeThingsModel` | `BiggestThingsViewModel` |
| `LargeThingMoving` | What keeps one of those things out of the Trash, what would go with it, and moving it there and back. | `LargeThingsModel` | `BiggestThingsViewModel` |
| `WholeMacGiving` | The `WholeMac`, once there is a home to scan, and a turn to move something with it: no scan, clean or other removal has the rows meanwhile, and what Pengki listed in it is measured again. It also writes down what goes or comes back: a quit waits from the start of the move. | `ScanModel` | `LargeThingsModel` |
| `WholeMac` | Looking for what else is big and looking through one thing, and moving one to the Trash and back. | The kit's `Engine` | `LargeThingsModel` |
| `UpdateChecking` | Whether the build updates itself, whether a check can start, starting one, and the update that waits, with installing it once it is downloaded. | `UpdatesModel` | `MenuBarViewModel` |

Three things have no protocol, on purpose:

- **`AppCoordinator`.** Nothing depends on it: it calls the models and sets
  their hooks (`scan.onStart`), and nothing calls back into it. Its tests
  build it on a fake home and check that wiring.
- **The view models, as views see them.** A view takes its view model's
  class from the environment, as SwiftUI's `@Environment(Type.self)` needs.
  The layout tests and the screenshots cover the views.
- **`Preferences`.** It is settings, already behind `PreferencesStore`, and
  a test builds it on an in-memory store in one line.

Below the models, the kit's own protocols fake the world: the disk,
processes, simctl, brew, git, the Trash and the clock, in `Dependencies`;
the app adds quitting apps, notifications, updates, the Dock icon,
bringing the app forward, quitting it and asking first, opening it at login, the
command line tool's link, the trackpad's ticks, the crunch, the
preferences store and the last scan's file.

### Folders

The app's folders follow those kinds, and its tests use the same ones.

| Folder | What's in it |
|---|---|
| `App` | `PengkiApp` (the scenes, what the App Intents reach, and the app delegate every quit goes through), `AppCommands` and `HelpCommands` (the menus), `AppCoordinator`, the daily scan and the growth check. |
| `Protocols` | What the models and view models see of each other. |
| `Intents` | The App Intents, Scan and Get Reclaimable Space. |
| `Models` | The shared models and `Preferences`. |
| `ViewModels` | A view model per screen, `BigThingRemoval` and `Removal`. |
| `Values` | Plain values that work out the numbers and the words, among them `Tally` (the totals), `StatusText` and `CleanPrompt` (the words), `LastUse` (when something was last used), `TimeAgo` (how long ago that was, for every row) and `DatedUse` (on which day, for the inspector), `BiggestThings` (the biggest single things from every screen, as one list), `RingBite` (a segment while a clean eats it) and `WindowLayout` (the columns' sizes). |
| `Views` | A folder per screen (`Overview`, `Cleaned`, `Xcodes`, `Runtimes`, `Simulators`, `Worktrees`, `Android`, `Agents`), the window's frame (`Window`), `MenuBar`, `Settings`, pieces the screens share (`Shared`, among them `ListKeys`, a list's keyboard: one Tab stop, the arrows inside it), and `Style`: the palette, the status colors (`StatusColor`), how the charts draw at each contrast (`ChartContrast`) and the icon. |
| `System` | The app's own ways into macOS: its live dependencies, quitting Xcode, Reveal in Finder, the pasteboard, opening a page in the browser, Sparkle, the Dock icon, bringing the app forward, quitting it and asking first, the login item, the command line tool's link, the trackpad's ticks, the crunch, and when launching finishes. |
| `Debug` | Development builds only: the debug launch and the screenshots. |

### A scan

```mermaid
sequenceDiagram
  actor You
  participant Header as CenterHeaderView
  participant Scan as ScanModel
  participant Engine
  participant Coordinator as AppCoordinator
  You->>Header: Scan Again
  Header->>Scan: scan()
  Scan->>Coordinator: onStart
  Coordinator->>Coordinator: clear the marks, set what is in the Trash apart to put back, forget the panel's last clean
  Scan->>Engine: scan(.interactive)
  par the items, four at a time
    Engine-->>Scan: started, progress, finished
    Scan-->>Header: the rows change, views redraw
    Engine-->>Scan: done, once the last item is measured
    Scan->>Coordinator: onItemsMeasured
    Coordinator->>Coordinator: select the first, if nothing is selected
  and the listings, from the start
    Engine-->>Scan: extras, worktrees, Android, agents
  end
  Scan->>Scan: keep it for the next launch
  Scan->>Coordinator: onFinished
  Coordinator->>Coordinator: DerivedData grew past the threshold? Notify
```

### A clean

```mermaid
sequenceDiagram
  actor You
  participant Window as The window
  participant Cleaning as CleaningModel
  participant Apps as RunningAppsModel
  participant Scan as ScanModel
  participant Marks as MarksModel
  participant Engine
  You->>Window: Clean the marked items
  Window->>Cleaning: requestClean(items)
  Cleaning->>Apps: refresh()
  alt Xcode or Simulator is open and an item needs them closed
    Cleaning-->>Window: pendingClean, quit Xcode and Simulator?
    You->>Window: Quit and Clean
    Window->>Cleaning: quitAppsAndClean(pending)
    Cleaning->>Apps: quit(apps)
  end
  opt deleting for good, simctl or brew removes it, or it holds a kept folder
    Cleaning-->>Window: pendingClean, confirm?
    You->>Window: Clean
    Window->>Cleaning: confirmClean(pending)
  end
  Cleaning->>Scan: beginCleaning()
  Scan-->>Cleaning: the Engine, as a Cleaner that writes down what went, or nil while a scan runs
  Cleaning->>Apps: refresh(), as Xcode or Simulator may have opened since
  loop each item, skipped if it needs them closed and one is open
    Cleaning->>Scan: startCleaning(item)
    Cleaning->>Engine: clean(result, mode)
    Engine-->>Cleaning: removed so far
    Cleaning->>Scan: cleaningProgress, apart from the rows: only its row, the inspector and the ring redraw, counting down in place
    Cleaning->>Apps: refresh(), for the next item: nothing waits between this one's end and its start, so the window draws both at once
    Cleaning->>Scan: finishCleaning(item, outcome), or finishCleaningParts(item, left) if some folders stayed: the ring's total rolls
    Cleaning->>Marks: cleaned(item), no longer ticked, if something went
  end
  Cleaning->>Scan: endCleaning(warnings:), kept for the next launch
  Scan->>Engine: measureDiskSpace(), off the main actor
  opt something was skipped, couldn't be removed, or all of an item was already gone
    Cleaning-->>Window: cleanNotice, what was left alone or already gone, a line an item when it's a lot
  end
```

`RecordingCleaner` is the `Engine` as a clean gets it. After a clean or a Put
Back, `RecordWriter` adds what changed to the record. Only a quit waits for that,
two seconds at most. So a slow record holds up no clean, and one that can't be
written fails none: the unified log says so. `RecordWriter` writes through
`CleanedModel`, which counts what is missing. The kit works out the line
(`CleanOutcome.line(of:by:at:)`),
so the command line tool can write the same one. It counts what went: a skipped
folder doesn't count, and one that only went in part has no amount, as nobody can
tell how much went. Nor has it in later cleans until it is measured again, since
its row keeps the scan's size: one `RecordingCleaner` serves all the cleans of a
scan, and remembers. A Put Back counts only what came back, off the clean it was
in, however many scans ago. What is deleted counts as the bytes that left the
disk, more or fewer than the scan measured, as at least those when FileManager
took more, and as unknown when none did; what goes to the Trash counts at the
scan's size, also a folder that isn't in its item's, as one that just changed.
There, a folder the scan couldn't read, or doesn't measure, as those Xcode didn't
make, is of an unknown size.
simctl and brew count at the size the scan gave, for good, when they succeed.

While an item goes, the ring eats its segment bite by bite, or the share of it
that the ticked folders take, which `CleanShare` works out. `RingBite` says
how many bites the clean has got to, `BiteShape` cuts them in points,
`BiteChews` times them, `BiteCrumbs` drops the crumbs, and `RingBiteView`
draws it all. `RingBitesView` lays them over the window's ring and the menu bar
panel's, each from the `RingMeal` its view model hands it; in the panel,
`PanelCaches` joins the bites of a row's items. The blocks do the same with `BlockBite`, `BlockShape` and
`BlockBiteView`; `Bitten` and `ChewingView` hold what the two share.
[design.md](design.md#a-cleans-bites) says how a bite feels and
sounds.

### App Intents

Scan and Get Reclaimable Space run from Spotlight and Shortcuts. They have
no App Shortcuts, the phrases Siri knows, which macOS doesn't offer. An
intent takes the protocols as `@Dependency` properties, which
`PengkiApp.init` registers with App Intents' `AppDependencyManager` before
one can run, as the system may launch the app just to perform one. The
coordinator doesn't, as tests build many of it at once. `perform()` only
calls the protocols: what it decides is in `ReclaimableSpace` and
`WindowViewModel.open(_:)`. macOS has no App Intents routing to scenes
(`onAppIntentExecution`), so the window's scene opens the window each time
`openRequests` grows: the scene is there while the window is closed and the
menu bar item is off, when no view is. Nothing cleans from an intent yet.
[Packaging](packaging.md) says where the system reads them from.

### Layout

Layout decisions that depend on width are made from a `GeometryReader`
around the center column, outside its scroll view: cards read `cardWidth`, are
as tall as their rows and have no minimum width, so no view's minimum size
follows the width it last had, and a scroll bar never changes the columns;
`WindowLayout` holds the column sizes the layout tests check every screen
against, and `SettingsLayout` the sizes Settings opens at and resizes down to.

## Tests

[development.md](development.md) has the three layers. In the app:

- Each model and view model has its own test file, named after it, that
  builds it with fakes for the protocols it takes: an `OverviewViewModel`
  gets a `FakeScanResults` with the rows the test needs, a `CleaningModel`
  `FakeScanRows` and a `FakeCleaner` that touches no disk. `Tally`,
  `StatusText` and `CleanPrompt` are checked without a model.
- Some behaviour only shows with the real pieces together, so a few tests
  build the whole app on a fake home: the coordinator's wiring, the views'
  layout, and, in `Flows`, a clean from the question to the folders gone and
  back from the Trash. The accessibility tests read a view's tree as
  VoiceOver does (`AccessibilityTree`) and press its elements.

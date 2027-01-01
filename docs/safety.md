# Safety and privacy

Pengki deletes files, so it is built to keep anything it isn't sure about.
These are the rules it follows.

If it ever deletes, or would delete, something it shouldn't, please report it
privately, as [SECURITY.md](../SECURITY.md) describes.

## Nothing goes without you

- **A scan only looks.** In the app nothing is marked until you mark it, and
  nothing goes until you press Clean. `pengki` on its own only reports.
- **The app uses the Trash.** Put Back returns what you cleaned, until you quit
  Pengki, however many scans run meanwhile; after that, the folders are still in
  the Trash. It never replaces anything: when a tool has made the folder again,
  the new one stays, and so does yours, in the Trash. It can't return what you
  emptied from the Trash. Either way it says so. Simulators, runtimes,
  Homebrew's files and worktrees with nothing to lose skip the Trash, so the app
  asks first. Deleting everything for good is a setting, and asks too. What
  you clean from the menu bar always goes to the Trash.
- **The command line tool doesn't.** `pengki --run` deletes for good, after
  asking. Where there is no terminal to ask in, it deletes nothing and says
  to run it in one; `--yes` skips the question. It cleans every cache in its
  first list, your projects' `node_modules`, Pods and Cargo `target` folders
  too, and those need an `npm install`, a `pod install` or a full build
  before a project runs again. To keep them, add
  `--skip node-modules,cocoapods-pods,cargo-builds`.
- **It asks before quitting during a clean.** Finish the item it is on and
  quit, quit now, or cancel. Either way of quitting starts no other item, but
  quitting now can leave the one it is on partly cleaned, which the next scan
  shows. When your Mac logs out, restarts or shuts down it asks nothing: it
  starts no other item and goes within two seconds, which can cut an item
  short too.
- **It waits for Xcode.** DerivedData, the shared compilation caches and
  package checkouts, Device Support, the device install cache and simulators
  without a runtime wait until Xcode and Simulator have quit. The app offers
  to quit them; `pengki --run` stops and says which to quit. In the app a
  single DerivedData project can go while Xcode is open, after a question.
- **Homebrew keeps your formulae.** `brew cleanup` would also uninstall the
  dependencies nothing uses any more. Pengki tells it not to, with
  `HOMEBREW_NO_AUTOREMOVE`, so only old versions and downloads go. A
  `brew.env` file that sets it to `0` still wins, since Homebrew reads that
  last.
- **It never runs as root.**

## Your code stays

- **No build folder git tracks.** A scan lists one only when git can show that
  your project tracks nothing in it, and a clean asks again right before the
  folder goes. Any doubt leaves it out.
- **No repository inside, unasked.** A dependency you cloned into
  `node_modules` may hold work your project's repository can't see. The app
  puts a yellow warning on such a folder and asks before cleaning it, and
  `pengki` keeps it. Both look again right before a folder goes, and one that
  got a repository since the scan stays, with a warning. The clones SwiftPM and
  Xcode make of your packages don't count, since resolving the packages makes
  them again, but a worktree you made in one does, and so does a clone you made
  a worktree from somewhere else, since it has that one's history. If you've
  edited one in a `checkouts` folder, save your edits before cleaning. What
  Xcode made in DerivedData goes without that look.
- **No worktree's commits in a package's clone, unasked.** Git keeps the
  commits of a worktree in the clone you made it from. The caches Xcode's builds
  and SwiftPM share are full of clones, and so is each project's folder in
  DerivedData. One with a worktree's commits is treated the same: the app warns
  and asks first, and `pengki` keeps it, says where the worktree is, and cleans
  the rest of DerivedData. So is one Pengki can't read whole, since it may have
  some. Both look again right before it goes. A worktree you deleted by hand
  counts until you run `git worktree prune` in the clone.
- **No Xcode archive in a build folder, unless you pick it.** A script can leave
  an `.xcarchive` in a project's `build` folder, and it may be the only copy of
  a version you shipped. A folder that holds one, at any depth, counts in no
  size, and nothing takes it: not cleaning its item, not marking everything, not
  `pengki --run`, which names the archive in a warning and says to move it out.
  In the app it is among the item's folders, where you can tick it. Pengki then
  asks first, whatever Settings says, naming the archive and the day it was
  made, and moves the folder to the Trash, also with Move to Trash off. It looks
  again right before the folder goes, and keeps one that got another archive
  since the scan. A folder Pengki can't look all through always stays, since it
  can't tell what else is in it.
- **No folder with another disk in it.** A disk image, an external disk or a
  network share can be mounted inside a folder Pengki cleans, and deleting the
  folder would empty that disk too. Such a folder stays whole, and a note says
  where the disk is. Pengki looks again right before a folder goes, and keeps it
  when it can't tell. A worktree with a disk in it stays too: emptying the Trash
  would delete that disk's files. Eject the disk, and the folder or the worktree
  can go. `simctl` and `brew` remove their own files, and Pengki doesn't look for
  disks in those.
- **No build folder an agent may be using, unless you pick it.** One in a
  worktree outside your project folders counts in no size while anything in it,
  at any depth, has changed in the last two hours, and nothing takes it: not
  cleaning its item, not marking everything, not `pengki --run`, which says so
  in a warning. In the app it is among the item's folders, where you can tick
  it. Pengki then asks first, whatever Settings says: when it changed, that
  something may be building in it, and which program has a file open in it right
  then, if it finds one. It looks again right before a folder goes, and one the
  scan counted stays if anything in it changed in the two hours before. It
  doesn't try a second time when something holds the folder up. The worktree
  itself isn't touched, also when it is called `build` or `node_modules`. Build
  folders in your project folders don't wait. Two places are different: a
  worktree inside a folder Pengki cleans as Xcode's DerivedData, or inside a
  cache that goes whole, goes with that folder without waiting, and so does work
  you haven't committed there. In a DerivedData folder you chose, that is one
  inside a build folder or shared cache Xcode clearly made.
- **A DerivedData folder you chose keeps the rest.** Xcode can put DerivedData
  in any folder, even one with your projects in it. There Pengki cleans only
  the build folders and shared caches Xcode clearly made, and a note says that
  the rest stays. The app lists the folders it leaves alone, under Not made by
  Xcode. One goes only when you tick it there: marking DerivedData, or
  everything, never ticks it. Pengki asks first. It names the folder (past eight, the
  first seven and how many more), says whether it is or holds a git repository,
  and moves it to the Trash even when Settings says to delete for good. It looks
  again right before, and a folder where another repository turned up since
  stays. Some always stay, wherever that folder is: anything in your Library or
  in a hidden folder of your home folder, one that is or holds Xcode Archives,
  an Xcode or Android's tools, one that a git repository above it tracks, and
  one Pengki can't look all through. The scan looks two folders down, and gives
  no tick to one it sees must stay. If the reason is deeper, Pengki finds it when
  it looks all through the ticked folder, leaves it alone and says why. The
  default DerivedData folder goes whole, unless a project in it has a worktree's
  commits.
- **No worktree goes without saying what you'd lose.** You can remove any git
  worktree, one at a time, and only by asking: marking everything never takes
  one. Its branch stays. If only the worktree has something, the app names it
  and asks: changes you haven't committed, files git ignores, like a `.env`, an
  Xcode archive in a build folder, another git repository, commits on no branch,
  submodules, a lock, or that Pengki couldn't tell. Then the
  whole worktree goes to the Trash, even when Settings says to delete for good,
  and a new branch named `pengki-` and the worktree's name keeps commits no
  branch had. When git can't say whether it has any, there may be no such
  branch, and the question says those commits may be lost. Pengki looks again
  right before, and asks again if there is more. Only another disk mounted in it
  has to be ejected first. Put Back returns the worktree with its branch,
  changes and lock, until you quit Pengki or empty the Trash. It leaves the
  branch alone when that moved on meanwhile or is in use, and says so, as it
  does when git doesn't answer. After you quit, Put Back in the Finder still
  returns the folder, and for about three months git takes it for a worktree
  again, on no branch. A `git worktree prune`, or a `git gc` with a shorter
  `gc.worktreePruneExpire`, can end that at once, even while Pengki is open: the
  files still come back, but not what was staged or commits made in a
  submodule. One with nothing to lose goes for good, with `git worktree remove`.
  A `.DS_Store`, and what sits in a folder that is made again, don't count:
  `.build`, `build`, `target`, `dist`, `node_modules`, `Pods`, `.venv`, `.astro`
  or `.swiftpm`. Pengki goes by those names, and looks inside only for
  Xcode archives and git repositories. Those a branch has, and the clones of
  Swift packages, don't count. A repository's main folder is never listed.
- **Inside your home folder only.** Pengki acts on a folder only if it is a
  real directory, not a symlink, and sits strictly inside your home folder. It
  checks the path again right before the folder goes, and skips one that now
  leads elsewhere, with a warning. `simctl` and `brew` remove their own files,
  wherever they keep them.

## Only when you ask

- **Simulators.** The Simulators screen deletes or erases one, or deletes all
  the shut-down ones Xcode made for previews and tests, after asking. Cleaning
  the Overview's "Simulators without a runtime" takes only those whose runtime
  is gone, and leaves the ones for previews and tests.
- **Simulator runtimes.** The app removes one from the Simulator runtimes
  screen, after asking, with Apple's own `xcrun simctl runtime delete`. The
  command line tool never does.
- **Android emulators.** The SDK and emulators screen moves one in
  `~/.android/avd` to the Trash, after asking, and never deletes one for good.
  The question says that its apps and data can't be downloaded again, and
  whether it is running. Its folder and the file that starts it go together, and
  come back together, or neither does. An emulator kept in any other folder
  isn't touched. Cleaning everything and the command line tool leave them alone.
- **Gradle's folders.** The Gradle caches screen moves a folder in `~/.gradle`
  to the Trash, after asking, and never deletes one for good. The question says
  what may not come back, and whether Gradle or Android Studio is running. It
  looks again right before the folder goes, and asks once more if one has
  started. Marking or cleaning everything leaves these folders alone, and the
  command line tool never touches them.

## Never

- Xcode Archives: they hold the symbols that make your crash reports readable.
  Pengki looks for one only in the build and dependency folders of your
  projects, in the worktrees you remove, and in the folders Xcode didn't make in
  a DerivedData folder you chose. There are two exceptions, a worktree with one
  in it that you remove and a build folder with one in it that you tick: Pengki
  names the archive, asks, and moves the whole worktree or folder to the Trash.
  One that you, or a script, put in any other folder Pengki cleans or removes can
  go with that folder.
- Installed Xcodes, and Android Studio with its SDK. The app lists them, for
  you to remove.
- Build folders tracked in git.
- Any file outside your home folder, other than what `simctl` and `brew`
  remove of their own.

## Privacy

**Pengki collects nothing.** The app goes online for one thing, its own
updates. It asks GitHub for
`https://github.com/JaviLorbada/pengki/releases/latest/download/appcast.xml`
to see whether there is one, sending only the app's version, never a profile
of your Mac. It downloads one when you say so, or on its own if you turn that
on. It checks on its own only if you allow it; untick "Check for updates
automatically" in Settings > General to stop that. The command line tool makes
no network connections.

**What it reads and runs.** It reads folders in your home folder, and runs a
few developer tools to find and clean what they own: `xcrun simctl`,
`xcode-select`, `defaults` (to read where Xcode keeps DerivedData), `brew` and
`git`. The command line tool also runs `pgrep`, to see whether Xcode is open.

**What it keeps.** Its last scan, in `~/Library/Application Support/Pengki`,
and its settings, in its preferences. Beside the last scan, `cleaned.jsonl` is a
record of what the app cleaned: a line for each clean that took something and
each one put back, with when it was, which cache, how much, and whether it went
to the Trash or for good. It never names a folder or a project, and never leaves
your Mac. Lines older than about 90 days go when a new one is added, not before,
and a Put Back's line goes once its clean is that old. Only the last old line
stays, to say how far back the record goes.

**Reporting a problem.** Report a Problem… and Suggest an Idea… in the Help
menu open GitHub's issue form in your browser. The link carries Pengki's
version, and for a problem the macOS version, so GitHub sees those when the
page opens. Nothing is filed until you submit the form.

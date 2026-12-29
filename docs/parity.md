# Parity with the bash script

`pengki` started as a Swift port of `devclean`, a bash script in
[a dotfiles repository](https://github.com/JaviLorbada/dotfiles). Run under
the script's name, the tool prints exactly what the script prints, byte for
byte, which is how the parity checks run it.

## How it's tested

Three layers, all in CI. [development.md](development.md) has the commands.

1. **Swift Testing**: the kit and the app, on fake homes with fake tools. The
   tool's tests run `CommandLineSession`, the code the binary runs, with a
   buffer for a terminal.
2. **The script's own bats suite**, copied unchanged from the dotfiles
   repository, against the Swift binary: 57 of 57 pass. This is the
   acceptance test.
3. **Side by side**: the bash script and the binary run against the same
   fake home with the same stubs on `PATH`, for the report, `--help`,
   `--version`, `--json` and `--run`, and their output, exit status, tool
   calls and the folders left after `--run` are compared. They are identical.

## How the tool matches the script

The flags, environment variables, messages, exit codes and output are the
script's; as `pengki` the variables start with `PENGKI_`, not `DEVCLEAN_`.
Arguments are read with the script's own rules first (left to
right, the first unknown option fails, `--help` wins only if nothing before
it failed, `--skip` and `--projects` take the next argument whatever it is),
then handed to swift-argument-parser, which keeps the script's exact errors.
As `pengki` the tool also takes `--version` and `--json`, and its help lists
them; the script has neither, so under its name each is an unknown option
and the help is the script's.

The same goes for the items the script doesn't have: `compile-cache`,
`source-packages`, `cocoapods-pods`, `cargo-builds` and `node-modules`. As
`pengki` the tool lists them, and its help and `--skip` name them. Under
the script's name it never looks for them (`Item.known(by:)`), `--skip`
rejects them with the script's error and its list of items, and the help
leaves them out.

As `pengki` the tool also does each of these, which `ScanConfig` switches;
under the script's name it does what the script does:

- **Lists git worktrees** after the runtimes. The script doesn't look for
  them (`includeWorktrees`).
- **Looks for build folders in worktrees** outside the project folders too,
  and leaves one alone for two hours after its last change. The script searches
  only the project folders (`searchesWorktrees`).
- **Counts a build folder once.** A search keeps out of every other build
  folder (`.build`, `build`, `target`, `.venv`, `node_modules`, `Pods`), so
  a `.build` in Cargo's `target` is part of the outer one. Of those, the
  script's `find` keeps out only of `node_modules` and `Pods`, and lists that
  `.build` too (`outermostBuildFolders`).
- **Keeps a build folder that holds a git repository**, with a warning; the
  clones SwiftPM makes in `checkouts` don't count. The script lists the
  folder. A clean asks again, about this and about what git tracks, right
  before each build folder goes; the script checks only the path again
  (`keepsFoldersWithRepositories`).
- **Keeps a build folder that holds an Xcode archive**, with a warning, and
  looks again before a clean. It keeps one it couldn't look all through too,
  which may hold either. The script's `rm -rf` removes the archive with the
  folder, and all in a path too long for macOS. It leaves only a subfolder it
  can't read, and ends with an error (`keepsFoldersWithRepositories`).
- **Keeps a folder with another disk mounted in it**, with a warning. The
  script's `rm -rf` empties the disk, and then can't remove the folder it is
  mounted on (`keepsFoldersWithDisks`, `LiveFileSystem.emptiesMountedDisks`).
- **Tries a failed removal once more**, after the item's others, and warns
  only about a folder that failed twice. The script gives each folder one
  `rm -rf` (`retriesFailedRemovals`).
- **Says why a folder couldn't go**, such as "something was still writing to
  it". The script's warning names only the folder (`explainsFailedRemovals`).
- **Waits a minute at most** for Homebrew's dry run (`homebrewTimeLimit`), and
  for each project folder it searches (`projectSearchTimeLimit`). The script
  waits as long as they take.
- **Warns about a project folder macOS refused**, or one it gave up on. The
  script's `find` says nothing (`explainsGuardedFolders`).
- **Keeps the dependencies nothing uses** when it runs `brew cleanup`, which
  uninstalls them unless `HOMEBREW_NO_AUTOREMOVE` is set. The script leaves
  that to the environment, so they go. Its output is the same either way
  (`Tools.live`).
- **Cleans only what Xcode made in a custom DerivedData location**, and warns
  that the rest stays. The script removes the whole folder
  (`keepsOthersInCustomDerivedData`).

As `pengki`, a row with nothing to show says unknown when it couldn't
measure everything, where the script's says none: when Homebrew's dry run
took too long, a folder couldn't be read, or a search was refused a folder
or gave up on one.

As `pengki`, `--run` without a terminal to ask in says to run it in one.
The script's message says to add `--yes`, which a coding agent, having no
terminal, would take as the next step. `--yes` works the same under both
names.

Every tool is found through `PATH` when it runs, and runs with `LC_ALL=C`.

Sizes count allocated blocks the way `du -sk` does: every entry's
`st_blocks`, hard-linked files once, symlinks never followed. They print as
Finder writes them, in thousands and rounded, and Homebrew's sizes are read
in thousands, as Homebrew counts them.

Free space is Finder's figure, with what macOS frees on its own, and `df`'s
when that can't be read. Under the script's name the tool reads it as the
script does, through `osascript` on `PATH`, so the bats suite can stub it; as
`pengki` it asks macOS directly. The side by side check leaves it out, as it
changes between two runs.

## Where it's stricter than the script

- Device Support folder names containing a tab or newline broke the
  script's rows; they are kept and never listed.
- A DerivedData project name longer than 21 bytes is cut at a whole
  character, never in the middle of one.
- A runtime whose last-used date doesn't parse made the script abort; the
  port skips its age check.
- Git is asked about a build folder whatever its letter case, and when a
  variable such as `GIT_DIR` points git at another repository, the project's
  own is asked too. The script takes a `build` tracked as `Build`, or tracked
  only by the project, for untracked, and removes it.
- With `HOME` unset the script failed with "HOME: unbound variable"; the
  port says "HOME must be your home folder."
- A folder whose contents can't be read is reported with what could be
  measured, as the script did, and flagged as unknown so the app doesn't
  show zero.
- Playwright MCP kept each logged-in browser profile in an `mcp-*` folder
  inside `~/Library/Caches/ms-playwright`, which the script removes whole.
  When one is there, the port removes only the other folders, and the
  profiles stay.

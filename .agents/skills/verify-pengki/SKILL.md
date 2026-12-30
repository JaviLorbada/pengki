---
name: verify-pengki
description: Shows that a change to Pengki works by using the real app or command line tool on a fake home, the way a person would, and leaves proof the maintainer can judge in a minute. Use it once the tests pass and before saying a change works, and to reproduce a bug, to check what a clean deletes, or to picture a change. It is for developing Pengki; to find out what fills a disk, use the pengki skill.
---

# See a change work

Passing tests say the code does what its author thought of. These shipped with
every test passing, and a person found them within a day:

- Reveal in Finder on an item with 42 folders opened 42 Finder windows. The
  tests never asked Finder.
- A clean of a DerivedData folder the person had chosen took the projects they
  kept in it. The tests' fake home had nothing else in that folder.
- The window opened on another Space and couldn't be brought to this one.

So use the change as a person would, look at everything it touched, not only
at what it was meant to do, and say plainly what you couldn't look at.

## The one safe way

Start the app and the tool only through `Scripts/snapshot.sh`. It makes a
fake home in a temp folder, puts fake `simctl`, `brew` and `defaults` first,
sends the Trash to a folder of its own, and has macOS refuse the app every
write outside them. If macOS doesn't, the script stops before it starts
anything. Never start Pengki on the real home to check a change, never run
`pengki --run` yourself, and never pass `--yes`: the script won't either.

A run with `WIDTH` opens a window in front of whoever is using the Mac. Ask
first, or have their word for when. Right before each one, check that nobody
is there and that no other copy or recording is running, and wait if so:

```bash
ioreg -rd1 -c IOHIDSystem | awk '/"HIDIdleTime"/ { print int($NF / 1e9), "seconds idle" }'
ps -Ao pid=,comm= | grep -E 'Pengki Dev\.app|/xctrace$'
```

The released app may be open: leave it alone. Runs with `TOOL` open nothing.

If the Mac is locked, pass `ACTIVE=1`, or lists take no clicks or keys. If its
display sleeps, the pictures come out empty: start `caffeinate -u -t 60` in the
background first, which wakes it for a minute.

## 1. Say what should happen

Before you run anything, write down what a person will see and, for a clean,
which folders will go. Written afterwards, it only describes what came out.
Then add what could go wrong: many of a thing instead of one, none, a name
with a space, something of the person's right beside what goes.

If the fake home doesn't have that, add it with a few lines of bash in a file
outside the repository, given as `SETUP`. In it `HOME` is the fake home, and
`STUBS` the folder of fake tools, which it may replace.

## 2. Drive it

Build with `make build`, so the script finds it built, and put
`Scripts/turn.sh` before the script, so it waits its turn.

| The change touches | Drive it with |
|---|---|
| The tool | `TOOL="--skip homebrew"`, or `TOOL=""` for the plain report |
| The window | `WIDTH=1280 STEPS="click:Scan Again;key:down"` |
| Settings | the same, after `PERFORM="Pengki Dev/Settings…"` |
| A clean | both of the first two: see below |
| The menu bar panel | `WIDTH=1280 MENU=1`, with `BEHIND=black` or `colors` for what its glass takes on, white without it; how it opens and closes needs a person |
| The menu bar item | no `WIDTH`, and `menubar-light` as the screen, which also draws a stand-in for the panel |
| An update | `UPDATE=ready` shows one waiting; `Scripts/try_update.sh` installs one, and needs a person's clicks |

```bash
make build
WIDTH=1280 SELECT=node-modules STEPS="click:Reveal in Finder" \
  Scripts/turn.sh Scripts/snapshot.sh build/verify/after overview
```

`click:` takes a control's name as VoiceOver reads it, or its start if that
fits only one. Otherwise it clicks nothing and the trace lists the names. `click:900,40` is a
point instead. `key:` takes `up`, `down`, `left`, `right`, `space`, `return`,
`escape`, `tab` or a letter, and `cmd+` before it. The top of the script has
the other options, to pick the screen, the item, the size and the appearance.

It leaves, in the folder you give it:

- `overview-1280-1.png` and on, the window after each step;
- `overview-1280-steps.txt`, what each step hit, and how many windows Finder
  had before and after;
- `overview-1280-files.txt`, what went, what is new and what changed in the
  fake home, and how much stayed.

Run the same steps on the build before your change. In a worktree of the
commit before it, check out this branch's `Scripts/snapshot.sh` and
`Sources/PengkiApp/Debug`, build, and give that app as `APP`. If both runs
look the same, the steps don't reach the change.

Finder is the real one. Reveal in Finder opens real windows, which stay open
when the run ends: pick an item with two or three folders, and say in your
report which windows you left.

## 3. Look

Open every picture and read every file yourself: a run that ended well only
says that nothing crashed. Compare them with what you wrote in step 1. Then
look for what you didn't expect: a second window, text cut off, a total that
doesn't add up, a file under New or Changed. A step that says it found
nothing, or hit something else, is a failed run, not a detail.

## A clean

The proof is the fake home. Put something a person would miss beside
everything the change can delete: source, a file on its own, a repository, a
link to a folder elsewhere, a build folder git tracks. Then clean:

```bash
SETUP=/tmp/beside.sh TOOL="--run" Scripts/turn.sh Scripts/snapshot.sh build/verify/after clean
```

`clean.txt` is what the tool said, and `clean-files.txt` what it did. Every
line under Gone must be on your list from step 1, and everything on your list
must be there. Changed must say nothing. What the tool said must match what
it did, in folders and in size. The fake `simctl` and `brew` delete nothing,
so the tool warns about both: leave them out with `--skip` unless the change
is about them.

Then clean the same item in the app, since its Trash, Put Back and rows are
its own. The files are listed once, at the end, so make two runs: one that
stops after its Clean button, and one that clicks Put Back too. If the app asks to quit Xcode, stop there: it means the real one.
Use an item Xcode doesn't touch instead, or wait until Xcode is closed.

## 4. Leave proof

In the pull request, under "Before and after":

- one line per thing tried: what you did, what you expected, what happened;
- before and after, side by side: the picture, or the Gone and Stayed lines;
- **Not checked**, always: what you didn't look at and why, with steps for a
  person to try it when it matters.

These always belong under Not checked when the change touches them, since a
session can't see them:

- how smooth something is: a picture doesn't move;
- the menu bar item's real panel, moving between Spaces or displays, dragging
  a window's edge, trackpad clicks and sounds;
- a menu open inside the window;
- permission prompts, the real Trash, real `simctl` and Homebrew, and a home
  as big as a real one;
- another version of macOS than this Mac's.

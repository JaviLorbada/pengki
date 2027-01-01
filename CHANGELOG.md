# Changelog

What changed in each release, newest first. What changed since is in
`changes`, a file per change, so two pull requests never edit the same lines.
A release collects them here, as its highlights and the rest, as
docs/releasing.md's Release notes says, and the release workflow takes the
version's notes from its section. A section can end with a Before and after
table of its pull requests' screenshots, which the release page shows and the
update window leaves out.

## 0.15.1

### ✨ Highlights

- 🛟 **Your commits don't go with a cache.** When you make a git worktree from a
  package that Xcode or SwiftPM downloaded, its commits are in that download.
  Before, a clean could take them without a word. Now the app warns you and asks
  first, and `pengki` keeps them and says where the worktree is.
- 🛟 **Red means gone for good.** Every question now has the same buttons. The main
  one is what you asked for, and Return presses it. A red one deletes what nothing
  brings back, and only a click presses it. Cancel is always gray.
- 🧭 **Carry on where you stopped.** Open the window again less than an hour after
  the last scan, and that scan, your marks and Put Back are still there. Before,
  with "Scan when Pengki opens" on, Pengki scanned each time and cleared the marks.
  It still scans at once when you stopped that scan, or changed the items or the
  project folders in Settings after it.

### 🧹 Also in this release

What Pengki leaves alone:

- 🛟 A folder that stopped being a build folder after the scan stays, and Pengki says
  why. Before, a `Pods` folder still went when its `Podfile.lock` was gone, for
  example.
- 🛟 `pengki --run` looks again for an open Xcode or Simulator right before it
  deletes. If one is open, it deletes nothing and says which to quit.
- 🛟 Playwright's browsers stay when their cache folder is a link to another folder,
  as with every other linked cache.
- 🛟 In a folder whose name starts with a combining accent, which is rare, Pengki now
  finds the files that git tracks, a mounted disk, and a worktree's Xcode archives
  and git repositories. Before, it could miss them: those files could be
  deleted, and that disk emptied.

What you can clean now:

- 🔍 A build folder with an Xcode archive in it is in the list with the others, with
  a yellow badge. Mark it to clean it: Pengki names the archive and asks first, and
  the folder always goes to the Trash.
- 🔍 A build folder in a git worktree that changed in the last two hours is in the
  list too, and says when it changed. Mark it to clean it: Pengki asks first, since
  a build may be running in it. The sizes don't count it, and they don't count a
  folder with an archive.
- 🔍 A build folder in a git worktree outside your project folders counts after two
  quiet hours, not a day.
- 🐞 A file that Finder left among a build folder's packages no longer makes Pengki
  keep that folder.

The rest:

- 💻 Install Pengki with Homebrew: `brew install --cask javilorbada/tap/pengki`
  brings the app and the command line tool.
- 🗂️ The question before a worktree goes has Move to Trash as its main button, and
  Return presses it. Escape still cancels, and the warnings are the same.
- 📊 Cleaned shows your last clean also when you quit Pengki right after it.
- 🐞 The menu bar panel offers Put Back only for what you last cleaned from it.
- 🧭 Pengki says "mark" everywhere for choosing what to clean, never "tick".

### Before and after

| | Before | After |
|---|:---:|:---:|
| A project in DerivedData with a worktree's commits | <img width="400" alt="Before: A project in DerivedData with a worktree's commits" src="https://github.com/user-attachments/assets/e74d1a40-4720-42a8-bd61-ec1257887690"> | <img width="400" alt="After: A project in DerivedData with a worktree's commits" src="https://github.com/user-attachments/assets/82148d62-f1c3-4d7c-9be9-e99732d2a649"> |
| Cleaning that project | It went to the Trash at once | <img width="400" alt="After: Cleaning that project" src="https://github.com/user-attachments/assets/b4fe7e9e-6509-4238-8cec-560a4b038488"> |
| Clean, and deleting for good | <img width="400" alt="Before: Clean, and deleting for good" src="https://github.com/user-attachments/assets/f4902cde-9e1c-4aaa-a419-d2708ee50600"> | <img width="400" alt="After: Clean, and deleting for good" src="https://github.com/user-attachments/assets/155c30a7-b7dd-4d63-bfbd-1171eec1ab1f"> |
| The questions about runtimes and simulators | <img width="400" alt="Before: The questions about runtimes and simulators" src="https://github.com/user-attachments/assets/70846c1d-d3a3-4778-8dad-6e1b31762dcc"> | <img width="400" alt="After: The questions about runtimes and simulators" src="https://github.com/user-attachments/assets/6f8562e2-b433-48e0-9b43-775450664be6"> |
| Moving a worktree to the Trash | <img width="400" alt="Before: Moving a worktree to the Trash" src="https://github.com/user-attachments/assets/afac2c99-702c-4ba6-ba13-30a442fbe4f7"> | <img width="400" alt="After: Moving a worktree to the Trash" src="https://github.com/user-attachments/assets/0af13060-951d-430b-97e1-dedfcf6d26bf"> |
| Cleaning a build folder with an Xcode archive | It couldn't be cleaned | <img width="400" alt="After: Cleaning a build folder with an Xcode archive" src="https://github.com/user-attachments/assets/f4999145-d78c-48d3-a567-fb0f6f5ddbb0"> |
| Cleaning a worktree's build folder that just changed | It couldn't be cleaned | <img width="400" alt="After: Cleaning a worktree's build folder that just changed" src="https://github.com/user-attachments/assets/217daf38-8127-41af-bf88-f65135302d68"> |

## 0.15.0

### ✨ Highlights

- 🍩 **Clean from the menu bar.** The panel has the ring now. Tick the
  caches you want gone and press Clean: they go to the Trash without opening the
  window, unless there is something to ask first. The first time, your three
  biggest are already ticked, so untick what you'd rather keep. Changed your
  mind? Put Back is right there.
- 🗂️ **Remove any worktree, knowing what you'd lose.** Pengki names what only that
  worktree has, such as changes you haven't committed, a `.env` or commits on no
  branch, and then you decide. It goes to the Trash, and Put Back returns it.
- 🔍 **See the biggest things in one list.** Whatever screen they are on, Biggest
  things has them together, starting with those gathering dust. Click one to read
  about it, and a button takes you to it.
- 🛟 **Put Back waits for you.** What you cleaned to the Trash can be put back until
  you quit Pengki, also after another scan. The Overview says how much there is,
  and a click takes you to it.
- 📊 **See what you've cleaned.** Cleaned, under Overview, adds up the
  last 7, 30 or 90 days, with a bar for each day or week and the caches it came
  from. The record stays on your Mac, and never has a folder's name.

### 🧹 Also in this release

Menu bar:

- 🧭 Pengki remembers what you ticked in the menu bar item's panel.
- 🧭 Homebrew, and simulators without a runtime, are deleted for good, so the
  panel has no tick for them: Open… takes you to them in the window.
- 🧭 The panel says which caches you cleaned, and Scan Now is beside when the
  last scan was.
- 🐞 The panel no longer shows 0 for a cache whose size couldn't be told.

Cleaning:

- 🛟 The question before a clean is easy to read: what downloads again, what
  rebuilds and what can't be put back, each with its size.
- 🛟 Quitting during a clean asks first: finish the item it is on, quit now, or go
  on cleaning. Logging out or restarting waits two seconds at most.
- 🧭 The inspector starts What happens with what comes after cleaning: nothing to
  redo, a rebuild or a download.
- 🧭 Settings > Items says what each item is and what happens after a clean, in
  a line under its name.

What Pengki finds, and what it leaves alone:

- 🔍 Build folders in git worktrees outside your project folders, such as the hidden
  ones coding agents work in, now count with the rest. One that changed in the last
  day stays, since a build may be running in it.
- 🛟 A build folder with an Xcode archive in it stays, since that can be the only copy
  of a version you shipped. So does one Pengki can't look all through.
- 🛟 A folder or a worktree with another disk mounted in it, such as a disk image,
  stays whole. The note says where the disk is, and to eject it first.
- 🛟 A build folder with a bare git repository in it, such as `build/api.git`,
  gets the same care as one with any other: the app asks first, and `pengki` keeps it.
- 🛟 The same goes for a `.build` folder when you made a git worktree from one
  of its package checkouts, whose commits would go with it.

Worktrees:

- 🗂️ Worktrees are listed by project, each by its branch, with its last commit and
  what only it holds. A menu shows one project alone.
- 🛟 Before a worktree goes, Pengki also looks in its build folders for Xcode
  archives and git repositories, and names them.
- 🛟 With `GIT_DIR` or a variable like it set, Pengki lists and removes each
  repository's own worktrees. Before, it could miss some, or remove one whose last
  commits were on no branch.
- 🐞 A worktree whose last commit git couldn't tell says so, instead of "no commits".
- 🗂️ The inspector lists the files git ignores apart from your changes, so a
  `.env` no longer looks like one of them.

Reading the window:

- 🧭 Long names are whole, in the lists, the sidebar and beside the ring and the
  blocks: they take a second line instead of being cut.
- 🧭 In a worktree's details and its question, a long name breaks between its words.
- 🧭 A card's note, such as that each Xcode keeps its own compilation cache, goes
  under its title in a narrow window instead of being cut.
- 🧭 Every row of a list keeps to the same columns, and its button ends in line with
  the list's own.
- 🧭 In the inspector's lists, the check mark and the size are level with a long
  name's first line.
- ♿ Orange and green words, such as "144 days unused" and "In Trash", are easy to
  read in the light appearance and on a selected row.
- ♿ In the light appearance, the picker between Ring and Blocks shows which one is
  chosen. With Increase Contrast it has an edge too.
- 🐞 The sidebar's last rows no longer show through the disk space at its foot.
- 🕰️ With several shared compilation caches or package checkouts, each says "in use
  now" while Xcode is open. Before, an old one was flagged as unused.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The menu bar item's panel | <img width="300" alt="Before: The menu bar item's panel" src="https://github.com/user-attachments/assets/61caf6bb-c4a7-4b37-b38d-80a5d5e8f92b"> | <img width="300" alt="After: The menu bar item's panel" src="https://github.com/user-attachments/assets/9d881d55-004c-47b9-b0ed-9bbf5e0d9b3c"> |
| Worktrees, by project | <img width="400" alt="Before: Worktrees, by project" src="https://github.com/user-attachments/assets/96b554ab-d2ff-4251-9e4e-d3f599c86dd2"> | <img width="400" alt="After: Worktrees, by project" src="https://github.com/user-attachments/assets/156fef7b-86bb-4fcd-9ada-d98c5dbf6344"> |
| Removing a worktree with work in it | <img width="400" alt="Before: Removing a worktree with work in it" src="https://github.com/user-attachments/assets/e28581dc-3709-4d9b-a5fd-2dc36deb3fc0"> | <img width="400" alt="After: Removing a worktree with work in it" src="https://github.com/user-attachments/assets/10d3db6f-d013-4cfe-923a-76f1abc4300d"> |
| Biggest things | | <img width="400" alt="After: Biggest things" src="https://github.com/user-attachments/assets/a2f7551d-3549-403f-be00-c34330b4d50e"> |
| The question before a clean | <img width="400" alt="Before: The question before a clean" src="https://github.com/user-attachments/assets/f55d496f-07c3-4a74-86df-221a3c33e093"> | <img width="400" alt="After: The question before a clean" src="https://github.com/user-attachments/assets/c637c1fd-1af0-417a-b1d7-3e5563250ea5"> |
| After another scan, Put Back is still there | <img width="400" alt="Before: After another scan, Put Back is still there" src="https://github.com/user-attachments/assets/57800d1a-0c0c-435e-94f1-38f231284c08"> | <img width="400" alt="After: After another scan, Put Back is still there" src="https://github.com/user-attachments/assets/fda74877-ea2f-4539-9025-a6b53fbc42b7"> |
| Cleaned | | <img width="400" alt="After: Cleaned" src="https://github.com/user-attachments/assets/21c3967b-0bf0-4b76-8ad3-8d1c79e78113"> |
| Settings > Items | <img width="300" alt="Before: Settings > Items" src="https://github.com/user-attachments/assets/e3135b7f-d5fb-4ce3-a429-1eb3c2f42424"> | <img width="300" alt="After: Settings > Items" src="https://github.com/user-attachments/assets/02019fce-633f-4e49-b3d1-f17194591d3e"> |
| Ring or Blocks, in light | <img width="400" alt="Before: Ring or Blocks, in light" src="https://github.com/user-attachments/assets/788c3a79-d028-491f-ab85-6621833c4e62"> | <img width="400" alt="After: Ring or Blocks, in light" src="https://github.com/user-attachments/assets/a81c1830-a924-406e-a4ed-418845475a0a"> |

## 0.14.2

### ✨ Highlights

- 🐞 **The ring waits for your click.** Moving the pointer over it could change
  the screen, from Xcode to Overview, say. Now only a click does.
- 🐞 **The panel gets out of the way.** The menu bar item's panel closes when you
  open Pengki, Settings or About from it, as a menu does, instead of staying on
  top of the window.
- ♿ **The panel reads well over anything.** Its gray text, such as the sizes and
  "Last scanned…", is easy to read whatever is behind it, also a white window in
  the dark appearance.
- 🛟 **Homebrew cleans only its leftovers.** Cleaning it no longer uninstalls the
  dependencies nothing uses any more. Only old versions and downloads go, as
  Pengki says.
- 🛟 **Other disks are left alone.** Deleting a folder for good leaves the files of
  a disk image or a network share mounted in it. Before, they could be deleted
  with the folder.

### 🧹 Also in this release

- 🧭 The title and status at the top of every screen have room to breathe: they sit
  beside the buttons, never under them, and no longer touch the line below. In a
  narrow window the buttons turn into symbols.
- 🐞 A click on the outer ring opens the right cache everywhere around it, and one
  outside the circle does nothing.

### Before and after

| | Before | After |
|---|:---:|:---:|
| Dark, over a white window | <img width="328" alt="Before" src="https://github.com/user-attachments/assets/b502618b-642c-4fcc-a7c2-ff212c2ec8e1"> | <img width="328" alt="After" src="https://github.com/user-attachments/assets/733bad0c-f125-4385-b456-53f948de453f"> |
| Light, over a black window | <img width="328" alt="Before" src="https://github.com/user-attachments/assets/7f97816a-96cd-4a51-8b34-75bbdd3ab569"> | <img width="328" alt="After" src="https://github.com/user-attachments/assets/4e19fe7d-b811-4519-8573-01ee950f64cd"> |
| Overview in a narrow window | <img width="328" alt="Before" src="https://github.com/user-attachments/assets/4c5c9f06-d995-47b2-951f-2978a0715b9e"> | <img width="328" alt="After" src="https://github.com/user-attachments/assets/c326363e-3082-41fd-bd71-b47df1fa7f55"> |
| Worktrees, light | <img width="400" alt="Before" src="https://github.com/user-attachments/assets/76380434-5b15-4f01-9924-46b2fc2b87f4"> | <img width="400" alt="After" src="https://github.com/user-attachments/assets/afe55c84-f463-496d-b08a-e104f878cef5"> |

## 0.14.1

### ✨ Highlights

- 🛟 **A git worktree is never taken for a build folder.** 0.14.0 and the
  versions before it could list a worktree called `build`, `target` or
  `node_modules` in a project as a build folder, with a warning. Cleaning it
  took the whole worktree, with work you hadn't committed. Now it stays, and
  Pengki checks again right before every clean.
- 🐞 **Clean again right away.** In 0.14.0 the app could crash when a clean or a
  scan started while the ring was still closing up after the last clean.

### 🧹 Also in this release

- 🛟 A build folder whose `.git` Pengki can't read stays, with a warning, since
  it may be a worktree.
- 🗂️ The build folders inside a worktree called `build` are listed one by one, as
  in any other worktree.

## 0.14.0

### ✨ Highlights

- 🧭 **Look at one cache at a time.** Click one in the sidebar to see all its
  items and nothing else, and Clean takes only what you marked there. The
  sidebar's names line up now too, and it opens a little wider so long ones fit.
- 🍩 **Every clean takes a bite.** The blocks are eaten from a corner now, as
  the ring is. Clean only some of an item's folders, and just their share goes,
  with tooth marks on what stays.
- 📂 **Clear out what Xcode didn't make.** If you chose your own DerivedData
  folder, tick a folder under Not made by Xcode to clean it. Pengki asks first,
  tells you about any git repository in it, and always uses the Trash, so you
  can put it back.
- 🤖 **Let your coding agent ask Pengki.** Settings > Command Line installs the
  skill that lets Claude Code and Codex ask what takes up space, and removes it
  again.
- ⚡ **The daily scan keeps out of your way.** It gives way to your builds and
  apps while it runs. A scan you start yourself is as fast as before.

### 🧹 Also in this release

- 🍩 The crunch with each bite is now a person biting a crisp. It's off until
  you turn it on in Settings.
- ⚡ The ring's total counts down in place as an item goes, then rolls once, in
  half the time.
- ⚡ Going from one item to the next in a clean takes the window half the work.
- 🗂️ Worktrees are listed sooner when you keep many git repositories.
- ⌨️ The arrow keys keep the selected row in view, however long the list, and
  lists such as Simulators open with the row you chose before in view.
- 🛟 When something takes a folder's place just as it goes to the Trash, Pengki
  tries to put it back. If it can't, it says where the folder went.
- 🛟 A build folder stays when you made a git worktree inside one of its package
  checkouts.
- 🛟 A folder under "Other" in DerivedData that something makes again during a
  clean stays.
- 🐞 Deleting more of an item's folders right after some others counts from the
  right size.
- 🐞 When you leave the selected item out in Settings, the next scan selects the
  biggest one left, instead of leaving the inspector empty.
- 📂 Put Back remembers every folder of an item you moved to the Trash since the
  last scan, not only the last ones. If you then moved the rest of the item
  there too, put that back first.
- 🐞 When Put Back leaves a folder in the Trash, the message covers one more
  reason: Pengki can't tell if it's the one it cleaned.
- 🐞 The inspector's Put Back waits while a runtime, a simulator or a worktree is
  being removed, instead of doing nothing.
- 💻 Settings > Command Line gives the right reason when it can't add a link:
  Pengki was moved while open, or macOS keeps it out of the folder.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The sidebar | <img width="200" alt="Before: names start in three different places" src="https://github.com/user-attachments/assets/e08b4a42-8f4c-4640-a469-170965456830" /> | <img width="200" alt="After: marks, names and sizes each line up in one column" src="https://github.com/user-attachments/assets/14e65c16-4120-4068-b6e8-cfe839e9fda9" /> |
| Clicking a cache | <img width="400" alt="Before: Homebrew clicked in the sidebar, with Overview still selected and every item listed" src="https://github.com/user-attachments/assets/2bd14822-3da0-4f5b-95bc-2b611eb9ba45" /> | <img width="400" alt="After: Homebrew stays selected in the sidebar, and the list shows only its items" src="https://github.com/user-attachments/assets/eccd6075-fa83-4121-9d7e-b1d80d501783" /> |
| Cleaning, in the blocks | <img width="400" alt="Before: a block vanishes as its clean starts" src="https://github.com/user-attachments/assets/4f36722b-e894-47db-ad69-cc4646f730d2" /> | <img width="400" alt="After: a block is eaten from its corner" src="https://github.com/user-attachments/assets/c0d9c666-fdd2-44b8-8bbd-a64593299117" /> |
| Cleaning some of an item's folders | <img width="400" alt="Before: the item's whole segment goes gray" src="https://github.com/user-attachments/assets/d1981f9c-1fa5-42b2-b207-c3d11f2d8f16" /> | <img width="400" alt="After: bites go out of the segment as the folders go" src="https://github.com/user-attachments/assets/26dabc80-ed18-4f77-bd77-c365352d6d34" /> |
| Folders Xcode didn't make | <img width="340" alt="Before: the folders are listed without ticks" src="https://github.com/user-attachments/assets/61422f8e-0545-41e5-ad8f-10f4b08f8ee6" /> | <img width="340" alt="After: each folder has a tick" src="https://github.com/user-attachments/assets/59f14ad0-18ac-459a-8cdc-7962fcaea9a0" /> |
| The ring's total | <img width="400" alt="Before: the digits roll all through each delete" src="https://github.com/user-attachments/assets/4e66a231-e0ce-4180-abc3-969f5d0d3a28" /> | <img width="400" alt="After: the total counts down in place and rolls once as each item goes" src="https://github.com/user-attachments/assets/00332ed6-1fb6-4aa1-88d5-4dd175dfa470" /> |
| Settings > Command Line | <img width="400" alt="Before: the tab installs only the tool" src="https://github.com/user-attachments/assets/e4187406-211f-4ce5-b007-643242f0a28e" /> | <img width="400" alt="After: the tab lists Claude Code and Codex too, each with Install" src="https://github.com/user-attachments/assets/f3b880e6-f179-455d-8832-7d9e57200454" /> |

## 0.13.1

### ✨ Highlights

- 🛟 **New folders in "Other" stay.** Cleaning "Other" in DerivedData leaves
  the folders made there since the last scan. In 0.13.0 it could take them too,
  even a project's build folder.
- 🐞 **The update window opens in front.** Check for Updates… in the menu bar
  item's panel closes the panel and brings the window up, instead of leaving it
  behind your other apps.

### 🧹 Also in this release

- 🛟 Each folder in "Other" is checked again right before it goes. One that has
  become a project's build folder since the scan stays.
- 🐞 When only some of the folders in "Other" can be cleaned, those now count as
  cleaned, and the ones moved to the Trash can be put back.
- 🐞 A loose file beside those folders stays, and no longer counts as cleaned.
- 🐞 Settings says what DerivedData's growth is measured from: the last scan or
  clean.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The growth setting | <img width="400" alt="Before: Settings says growth is measured since the scan before" src="https://github.com/user-attachments/assets/724f4380-a70d-4c88-b114-f5067f0109fe" /> | <img width="400" alt="After: Settings says growth is measured from the last scan or clean" src="https://github.com/user-attachments/assets/fa4d6522-0996-42a8-a6c8-3f05d9be63dc" /> |

## 0.13.0

### ✨ Highlights

- 🍩 **Watch Pengki eat what you clean.** The ring goes bite by bite, with
  tooth marks, flying chunks and crumbs, then closes up around what's left.
  Feel each bite on a Force Touch trackpad, and hear it too if you turn on
  the crunch.
- 🛟 **Your own files stay yours.** If you chose your own DerivedData folder
  in Xcode, Pengki now cleans only what Xcode made in it. Before, it cleaned
  the whole folder, with any projects of yours in it.
- ⌨️ **Get around with the arrow keys.** Up and down move through the list on
  every screen, and the inspector follows. On the Overview, Space marks the
  item you're on.
- 💻 **The `pengki` command, one click away.** Install, in Settings > Command
  Line, sets it up with no password, and from then on it updates with the
  app.
- 🤖 **Let your coding agent ask what fills your disk.** Claude Code and Codex
  can learn to check with Pengki and leave the cleaning to you. The
  [guide](https://github.com/JaviLorbada/pengki/blob/main/docs/guide.md#let-a-coding-agent-ask)
  says how to add the skill, which comes with the app.

### 🧹 Also in this release

- 🍩 The crunch is off until you turn it on in Settings, and plays at your
  Mac's alert volume.
- 🍩 The trackpad ticks only while Pengki's window is in front. System
  Settings' Force Click and haptic feedback turns it off.
- 🍩 An item the clean couldn't take keeps its place in the ring.
- 🍩 In Dark Mode, DerivedData and the shared compilation caches are a lighter
  blue, so they stand out in the ring, the blocks and the list.
- ⚡ Scans take less time to find the build folders in your projects.
- 🛟 The inspector lists the folders Xcode didn't make in your own DerivedData
  folder: where each one is, whether it's a git repository, and a button to
  reveal it in Finder.
- 🛟 A project you once built into its own folder stays there too, even renamed
  or copied.
- 🛟 If a new scan changes what a clean was asking about, your answer cleans
  nothing, and Pengki says so.
- 🛟 Pengki checks each build folder with git again right before cleaning it.
  If git started to track it, or a repository landed inside, it stays, and
  Pengki says why.
- 🛟 Build folders git tracks stay in two more cases: when git spells the name
  in another letter case, and when `GIT_DIR` or a similar variable points git
  at another repository.
- 🕰️ Worktrees without a commit for 30 days, or as long as you choose in
  Settings, get the orange flag, unless they have changes not committed.
- 🕰️ Simulators you never used get it too once they're that old, and say when
  they were made.
- ⌨️ Tab stops once at each list, instead of at every row.
- 📂 The inspector shows each folder's whole path, never cut in the middle.
- 📂 Right-click a folder in the inspector to reveal it in Finder or copy its
  path.
- 📂 Reveal in Finder lets you pick one of an item's folders, instead of
  opening a window for each at once, which could stop the Mac responding.
- 💻 `pengki --json` prints the report for scripts and coding agents to read:
  every item's folders and sizes, the total and the free space. It never
  cleans.
- 💻 `pengki --run` with no terminal to ask in now says to run it in one.
- 💻 Install leaves alone a `pengki` that's already there and isn't its own.
- ♿ VoiceOver says the ring's size, such as "Reclaimable space, 692.4 GB".
- 🗂️ Worktrees can be checked and removed even when git's settings hide
  untracked files. One with such files still stays.
- 🐞 With Open at login, the daily scan carries on by itself after a restart.
- 🐞 When some of an item's folders can't be cleaned, they stay on its row, and
  only what went counts as cleaned.
- 🐞 Cleaning an item whose folders were already gone, such as ones you deleted
  in Finder, says so and leaves it empty, instead of bringing back its old
  size. If only some were gone, only what Pengki took counts as cleaned.
- 🐞 When Put Back can return only some of an item's folders, only those go back
  on its row. The others still count as cleaned, and keep Put Back.
- 🐞 Put Back no longer brings back another folder that has the same name in the
  Trash.
- 🐞 "Other" in DerivedData counts as cleaned, and can be put back, even with a
  loose file such as `.DS_Store` beside its folders. Loose files stay.
- 🐞 A worktree, runtime or simulator you removed no longer comes back the next
  time Pengki opens.
- 🐞 Scan Again right after a clean no longer counts what you just cleaned.
- 🐞 Scan Again, pressed while simulators, Xcodes or worktrees are still being
  listed, runs to its end, and Stop stays there while it does.
- 🐞 DerivedData growing back after a clean now counts for the notification
  that it grew, which no longer says when it was smaller.
- 🐞 Quitting mid-scan no longer leaves a stubborn process behind.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The ring during a clean | <img width="320" alt="Before: each item cleaned turns gray, and stays in the ring after the clean" src="https://github.com/user-attachments/assets/9d4fe3fd-7879-4755-9366-c62138df8fe3" /> | <img width="320" alt="After: each item is eaten bite by bite, with chunks and crumbs flying off, and the ring closes up at the end" src="https://github.com/user-attachments/assets/45a62797-f0fd-469f-a69a-8031c972992a" /> |
| A bite, close up | | <img width="280" alt="A chunk tears off with tooth marks, and crumbs scatter from the cut and fall" src="https://github.com/user-attachments/assets/4464ca8b-d4e6-4092-b418-86ac736c588b" /> |
| With the crunch turned on | | https://github.com/user-attachments/assets/920f9ae5-df21-46e8-9251-4e35ff917066 |
| The arrow keys on the Overview | ↓ beeps, and Tab stops at every item | <img width="400" alt="Clicking the largest item, then down three times, Space marking Homebrew, down, up, up" src="https://github.com/user-attachments/assets/97f7856a-68ac-4c08-a545-6d1bd2419a16" /> |
| The arrow keys in Worktrees | ↓ beeps | <img width="400" alt="Clicking fix-login, then moving down and up the list, with the inspector following" src="https://github.com/user-attachments/assets/2492d3be-2bed-4860-b9f9-f80d307de1f8" /> |
| The arrow keys in Xcode versions | ↓ beeps | <img width="400" alt="Clicking Xcode 26.4, then moving down and up, with the inspector following" src="https://github.com/user-attachments/assets/ecfcc4d1-8055-4fc4-83ad-7c165659faa3" /> |
| The arrow keys in SDK and emulators | ↓ beeps | <img width="400" alt="Clicking Pixel 9, then moving down through every card, and up once" src="https://github.com/user-attachments/assets/4d7601f1-0620-45ab-9c94-dad0d4780c92" /> |
| The arrow keys on a coding agent's screen | ↓ beeps | <img width="400" alt="Clicking History, then moving down and up, with the inspector following" src="https://github.com/user-attachments/assets/9e0e1a12-3479-4b8f-aa0b-821f6506cba7" /> |
| Settings | <img width="400" alt="Before: three tabs, General, Folders and Items" src="https://github.com/user-attachments/assets/765b6a07-f2a5-497a-8ee8-42c9f3a2e3df" /> | <img width="400" alt="After: a fourth tab, Command Line" src="https://github.com/user-attachments/assets/07f1bd03-c549-4a92-907c-ac3907633a55" /> |
| The command line tool, once installed | | <img width="400" alt="The Command Line tab has Remove, and the line to add if Terminal doesn't find pengki" src="https://github.com/user-attachments/assets/10cb9cae-25d5-420d-bbd8-91e8fc2a9d9b" /> |
| Your own DerivedData folder, in the inspector | | <img width="300" alt="Two folders Xcode made can be cleaned; under Not made by Xcode, each other folder has its path, whether it is a git repository, and Reveal in Finder" src="https://github.com/user-attachments/assets/4811dd10-0b6b-4034-93d0-57b77712d166" /> |
| A git repository that landed in node_modules after the scan | <img width="400" alt="Before: the row says all 34 MB are in the Trash, repository included" src="https://github.com/user-attachments/assets/404b7d93-c9a1-429d-b060-c1fb554a70be" /> | <img width="400" alt="After: the row keeps the folder with the repository, 3 MB" src="https://github.com/user-attachments/assets/95a1b83d-b520-47a1-8b12-fa2c0b522edb" /> |
| The message after that clean | None | <img width="260" alt="Some things were left alone: it skipped dashboard's node_modules, since it holds a git repository, chart-kit" src="https://github.com/user-attachments/assets/2727d1fd-f371-4eb5-8394-2b5ba764c15e" /> |
| After a clean that couldn't take one of two folders | <img width="400" alt="Before: the row says all 84 MB are in the Trash, and nothing is left to reclaim" src="https://github.com/user-attachments/assets/451e22f2-8946-4190-a9ef-85d064cc92fc" /> | <img width="400" alt="After: the row keeps the folder that stayed, 34 MB, with Clean" src="https://github.com/user-attachments/assets/4ba8f7c6-e859-464d-9306-0b4fcf274391" /> |
| Cleaning an item whose folders were already gone | None | <img width="260" alt="Some things were already gone: npm cache, so there was nothing to clean" src="https://github.com/user-attachments/assets/6125e193-4262-43af-a5eb-9fed3588a8a4" /> |
| An item's folders, in the inspector | <img width="312" alt="Before: Reveal in Finder is a link that opens every folder, and long paths are cut in the middle" src="https://github.com/user-attachments/assets/65c0948e-1bbe-41a3-90c7-fec606d96463" /> | <img width="312" alt="After: Reveal in Finder is a menu of the folders, and each path shows whole" src="https://github.com/user-attachments/assets/1206481b-a80d-43a5-93b8-e7fbae626560" /> |
| A worktree without a commit for months | <img width="400" alt="Before: fix-login says committed 2026-09-14, in plain words" src="https://github.com/user-attachments/assets/c37cd4d2-b8d8-44f6-a2c9-c276cee11025" /> | <img width="400" alt="After: fix-login has an orange flag, 98 days unchanged" src="https://github.com/user-attachments/assets/db22236f-9071-4660-8c9e-27e7c809970b" /> |
| A simulator never used | <img width="400" alt="Before: the iPad Pro 13-inch is gray and says never used" src="https://github.com/user-attachments/assets/737cba87-d66e-4cbc-ac45-f745f762d8f0" /> | <img width="400" alt="After: it has an orange never used flag and says made 2026-09-14" src="https://github.com/user-attachments/assets/9c47f5bc-0018-4f95-80aa-8a25877b3cb3" /> |
| The ring in Dark Mode | <img width="400" alt="Before: the shared compilation cache's segment almost blends into the background" src="https://github.com/user-attachments/assets/e83a95ed-8e8d-4225-98be-98ebf85e6d2d" /> | <img width="400" alt="After: it and DerivedData are a lighter blue" src="https://github.com/user-attachments/assets/c34dd0ce-8d5b-4f12-84cc-b395130d87e2" /> |
| The blocks in Dark Mode | <img width="400" alt="Before: the shared compilation cache's block almost blends into the background" src="https://github.com/user-attachments/assets/c244d9cd-cdd3-4f86-a2dc-74db8136839b" /> | <img width="400" alt="After: it and DerivedData are a lighter blue" src="https://github.com/user-attachments/assets/635017ae-07e7-40d0-97b7-e6e4e7be369e" /> |

## 0.12.0

### ✨ Highlights

- 🕰️ **Spot what you haven't touched in ages.** Every item shows when you
  last used it, and anything idle for a month gets an orange flag.
- 🤖 **See what your AI tools leave behind.** Claude and Codex get their own
  place in the sidebar, with what each keeps on your Mac. Pengki only looks,
  and never touches their settings or sign-ins.
- 🛟 **You decide every clean.** Nothing starts ticked, so Pengki cleans only
  what you pick.
- 🍩 **Watch the space come back.** The ring's total counts down live as each
  item goes.

### 🧹 Also in this release

- ↕️ Sort by last use, and Pengki remembers your choice.
- 🕰️ Flags count the days the same way everywhere, VoiceOver included.
- ♿ Flags stand out without color, and with Increase Contrast.
- 🍩 Only the ring's total rolls its digits; every other number lands at once.
- ⚡ Cleaning and scanning feel smoother.
- ⚡ Xcode versions, runtimes and simulators show up a second or two into a
  scan.
- 🗂️ Worktrees holding a `.env` or other files git ignores now stay put.
- 🔐 Pengki tells you when macOS keeps it out of a folder, and how to let it
  in.
- 🔐 A folder waiting on macOS's permission prompt can no longer stall a scan.
- 🐞 Removing a simulator, runtime or worktree waits for the scan to end,
  instead of failing.
- 🐞 Clean is ready again right away when an item couldn't go.
- 🐞 What Pengki couldn't measure says unknown, not zero.
- 🐞 Stopping a scan, or quitting mid-scan, stops every tool it started.

### Before and after

| | Before | After |
|---|:---:|:---:|
| Each item's last use | <img width="400" alt="Before: each row names only the item and its family" src="https://github.com/user-attachments/assets/0a3b97c6-59e1-4263-bc6f-3504cbeda943" /> | <img width="400" alt="After: a label under each name says when it was last used, such as in use now or changed 7 months ago" src="https://github.com/user-attachments/assets/c9a1e0b1-7673-4398-90e1-c81228066867" /> |
| node_modules folders, in the inspector | <img width="400" alt="Before: the inspector shows the size and each folder, with no dates" src="https://github.com/user-attachments/assets/602b0e83-1901-4131-a83b-9be93060f92e" /> | <img width="400" alt="After: a last use under the size and under each folder, changed 3 months ago in orange" src="https://github.com/user-attachments/assets/71a67180-6c8e-4926-a9bd-148e14b7881f" /> |
| A recent last use | <img width="400" alt="Before: a gray label on every recently used item, shaped like the blue and orange ones" src="https://github.com/user-attachments/assets/8fe0d700-e681-475c-976e-01685638c6eb" /> | <img width="400" alt="After: changed last week in plain gray words; in use now and the orange labels stay" src="https://github.com/user-attachments/assets/eb0e8d14-ac92-4f5a-a834-49b9ebdd848c" /> |
| Orange labels, DerivedData selected | <img width="400" alt="Before: orange labels read changed 7 months ago in the list and used 3 months ago in the inspector" src="https://github.com/user-attachments/assets/8b42af03-8533-48d1-8199-c58b13602da3" /> | <img width="400" alt="After: they read 220 days unchanged and 110 days unused" src="https://github.com/user-attachments/assets/77be5aad-b35c-4cdd-9ced-7b88d97e221c" /> |
| A flagged runtime | <img width="400" alt="Before: the row says 205 days unused, the inspector looks unused" src="https://github.com/user-attachments/assets/4742fb42-32ac-410d-84c5-3769817af98e" /> | <img width="400" alt="After: the inspector says 205 days unused, no simulators, beside the size" src="https://github.com/user-attachments/assets/bd5e3d0e-2053-41de-8706-089632b8f42f" /> |
| Simulators, flagged after | <img width="400" alt="Before: flagged after 90 days unused" src="https://github.com/user-attachments/assets/e4000890-e59c-46f7-ac74-37ecffbceb44" /> | <img width="400" alt="After: flagged after 30 days unused" src="https://github.com/user-attachments/assets/598057a2-d57d-4919-a749-3175718cd08b" /> |
| A flag on orange labels | <img width="400" alt="Before: orange labels with words only" src="https://github.com/user-attachments/assets/ea86b11a-0910-4b82-ae02-5407e315396b" /> | <img width="400" alt="After: each orange label leads with a small flag" src="https://github.com/user-attachments/assets/85aadd26-0930-4509-95a9-4842186af833" /> |
| Without color: runtimes in gray | <img width="400" alt="Before: 111 days unused and selected look alike" src="https://github.com/user-attachments/assets/36ad97e8-9105-4952-a50b-79a0b443753d" /> | <img width="400" alt="After: the flag tells 111 days unused from selected" src="https://github.com/user-attachments/assets/7c5e2bc7-7ca5-45c6-98c2-e08cba5c0677" /> |
| Increase Contrast | <img width="400" alt="Before: labels on a faint tint" src="https://github.com/user-attachments/assets/3cfa45bc-6cb2-44ca-a881-e13797f7f65b" /> | <img width="400" alt="After: labels have an edge and a deeper tint" src="https://github.com/user-attachments/assets/6415462e-89fa-4071-9e07-6951ddd9cced" /> |
| Sort by | <img width="400" alt="Before: the Items header has Mark all and Mark none" src="https://github.com/user-attachments/assets/89b186bc-fb94-48ad-b15e-bb393cf9c7a8" /> | <img width="400" alt="After: Sort by, set to Size, joins them" src="https://github.com/user-attachments/assets/7e84be69-c5f7-424c-948f-e6abcdccc0c7" /> |
| Sorted by last use | | <img width="400" alt="Items, longest unused first: Old Device Support, changed last year, leads" src="https://github.com/user-attachments/assets/62e8eb32-ec4b-4229-9423-7f8a4ccf4df2" /> |
| Opening again, Last Used picked last time | <img width="400" alt="Before: the list opens largest first" src="https://github.com/user-attachments/assets/1bdeb62a-f5b8-4da2-954d-ed4ff389f787" /> | <img width="400" alt="After: the list opens longest unused first" src="https://github.com/user-attachments/assets/96ed16ff-161e-4bd3-999a-82f4d7e111db" /> |
| The sidebar | <img width="400" alt="Before: the sidebar ends with Git and Worktrees" src="https://github.com/user-attachments/assets/b25937c2-e9e3-4d7f-9285-c46ffeec31bd" /> | <img width="400" alt="After: a Coding agents group lists Claude and Codex with their sizes" src="https://github.com/user-attachments/assets/20c72739-a14b-41b9-bb6b-0cda91023879" /> |
| A coding agent's screen | | <img width="400" alt="Codex keeps 113 MB of history in 2 folders and 9 MB of caches; Pengki only lists them" src="https://github.com/user-attachments/assets/29d3d1a3-6dc1-4d4f-82bb-fa4da741d013" /> |
| The Overview right after a scan | <img width="400" alt="Before: DerivedData, the compilation cache and the package checkouts ticked; the footer says 3 marked, 223 MB, and Clean 223 MB is ready" src="https://github.com/user-attachments/assets/e6414281-714c-4457-922f-0cae60e41a67" /> | <img width="400" alt="After: nothing ticked; the footer says Nothing marked, and Clean marked is dimmed" src="https://github.com/user-attachments/assets/aa14b6ad-f373-446e-89c6-68f5ad7fb14a" /> |
| The ring's total during a clean | <img width="320" alt="Before: the total holds, then drops in jumps as each item finishes" src="https://github.com/user-attachments/assets/69efe473-d956-47ae-9ad8-e1148a78ce43" /> | <img width="320" alt="After: the total counts down smoothly as each item goes" src="https://github.com/user-attachments/assets/40e6cd29-84ad-486b-b027-415d3492e306" /> |
| A clean at real speed, where only the ring's total now rolls | https://github.com/user-attachments/assets/6d003a05-9771-47d5-963d-1354f0ecfe35 | https://github.com/user-attachments/assets/93fa3644-b65b-425e-81c9-5d3d9c59516e |
| After a clean that couldn't take its item | <img width="400" alt="Before: the footer says 1 marked, 44 MB, and Clean 44 MB is dimmed" src="https://github.com/user-attachments/assets/383afbb7-b9ba-49f4-862f-43a2d4b560ab" /> | <img width="400" alt="After: the same footer with Clean 44 MB ready" src="https://github.com/user-attachments/assets/a6aa234e-5fe4-4062-816d-ec93b79afef7" /> |
| A worktree holding an ignored .env | <img width="400" alt="Before: add-payments has nothing to lose and offers Remove Worktree" src="https://github.com/user-attachments/assets/ea8f7666-ee66-48d0-ab09-8c4a2f722c06" /> | <img width="400" alt="After: it holds .env, which git ignores, so it stays, and the inspector lists .env" src="https://github.com/user-attachments/assets/955dec02-72c4-4b31-bb27-9cb63b9dc8eb" /> |
| A worktree with only .swiftpm ignored | <img width="400" alt="Before: fix-login holds .swiftpm/, which git ignores, so it stays" src="https://github.com/user-attachments/assets/a428f6b2-e974-440e-a543-f93f39e44c8b" /> | <img width="400" alt="After: fix-login has nothing to lose and offers Remove Worktree" src="https://github.com/user-attachments/assets/b4c08c00-8061-4762-8931-59a9c718e683" /> |
| Simulator runtimes while a scan runs | <img width="400" alt="Before: Remove is on, and could only fail" src="https://github.com/user-attachments/assets/6b31ff15-5e50-488c-bc67-229f2ad84dc0" /> | <img width="400" alt="After: Remove is dimmed until the scan ends" src="https://github.com/user-attachments/assets/3c7fe80f-bbcd-416c-9869-fd6de490f554" /> |
| A project folder that never answers | <img width="400" alt="Before: 35 seconds in, 10 of 16 items measured, the project rows waiting, and no note" src="https://github.com/user-attachments/assets/d1110c11-d737-4f24-af4b-64e24f53587c" /> | <img width="278" alt="After: all 16 items, and a note that the search didn't finish on a project folder" src="https://github.com/user-attachments/assets/e444d409-4396-4359-bcce-fba1f4a3a6df" /> |
| A folder macOS refused | <img width="400" alt="Before: all 16 items and no note; the folder is skipped without a word" src="https://github.com/user-attachments/assets/fdb6e775-2fd1-4a5c-bcfd-aa79c8ec4a0b" /> | <img width="400" alt="After: a note that macOS didn't allow access to the folder, and where to allow it" src="https://github.com/user-attachments/assets/6829cc2b-347e-4f9a-9220-95ce11e21348" /> |
| node_modules folders, after macOS refused the search | <img width="400" alt="Before: node_modules folders, 0 KB, nothing to clean" src="https://github.com/user-attachments/assets/0758f7fc-6350-4b4c-87a7-bbee6d39080a" /> | <img width="400" alt="After: node_modules folders, size unknown" src="https://github.com/user-attachments/assets/002cad06-fb67-4428-b748-8f4ee4168da2" /> |

## 0.11.0

Pengki has a new icon, a glass ring with a bite out of it. Scans finish
sooner, and the biggest sizes count up from the first second, where you can
see them. Spotlight can start a scan, or say how much the last one found.
And when a clean leaves a folder alone, it says why, in an alert that fits
the screen.

- Pengki's new icon is a glass ring in the chart's five colours, with a
  bite out of the blue segment. The menu bar keeps its ring.
- A scan searches your project folders once for node_modules, Pods,
  Cargo and build folders together, instead of once for each, so it
  finishes sooner.
- The Worktrees list finds its repositories in the same search as the
  build folders, instead of searching your project folders again. Like
  them, it no longer looks inside build, target and .venv folders, whose
  repositories are a build's own checkouts.
- A scan measures DerivedData and the compilation caches right after the
  quick items, so the biggest sizes count up from the first second,
  instead of last.
- node_modules, Pods, Cargo and build folders count up as each one is
  found, instead of showing their size only once the search of your
  project folders ends.
- While a scan runs, the items being measured lead the Overview's list,
  so their sizes count up where you can see them, and each moves to its
  place by size once measured.
- Spotlight has two Pengki actions: Scan opens the window and starts a
  scan, and Get Reclaimable Space says how much the last scan found,
  without scanning again.
- When a clean can't delete a folder, the app and `pengki` say why, such
  as "something was still writing to it" or "some of it is locked or
  protected by macOS".
- A clean tries a folder it couldn't delete once more, after the rest of
  its item, so one that something held up for a moment still goes.
- Why a clean couldn't delete a folder goes to the system log, under the
  Clean category, to find what held it up.
- When a clean leaves a lot alone, its alert stays short enough to fit
  the screen, with a line for each item and its OK button in reach. Show
  All lists everything in a sheet that scrolls, and you can select and
  copy from it. A put back that leaves many folders in the Trash does the
  same.
- The alert after a clean that left things alone puts a blank line
  between them, so each folder and why it stayed reads as one. Show All,
  and a put back's list of folders still in the Trash, do the same.
- The menu bar item's panel closes when you switch to another Space, as a
  menu does, so the next click on the item opens it on the Space you're on.
- A scan stops waiting for Homebrew after a minute, so a stuck `brew`
  can no longer keep it from finishing. Homebrew's size then shows as
  unknown, in the app and in `pengki`, whose report now says unknown for
  anything it couldn't measure, where it said none.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The icon, light, 256 px | <img width="256" alt="Before: a coloured ring above a frosted dish" src="https://github.com/user-attachments/assets/c4d0988a-53a4-4243-b9f4-43f8bb265267" /> | <img width="256" alt="After: a glass ring with a bite, on a frosted white grid" src="https://github.com/user-attachments/assets/d219b073-74f3-47f7-aedd-7330781feb7a" /> |
| The icon, light, 32 px | <img width="32" alt="Before: a coloured ring above a frosted dish, 32 px" src="https://github.com/user-attachments/assets/7d70f0ba-1209-4ba4-bdf2-8c2a023bd9df" /> | <img width="32" alt="After: a glass ring with a bite, on a frosted white grid, 32 px" src="https://github.com/user-attachments/assets/5f349642-f5b1-419e-b737-ff2559f4b49c" /> |
| The icon, dark, 256 px | <img width="256" alt="Before: a coloured ring above a dish on indigo" src="https://github.com/user-attachments/assets/f13af8a5-a384-4d72-b57d-3af29b255d81" /> | <img width="256" alt="After: a glass ring with a bite, on an indigo grid" src="https://github.com/user-attachments/assets/eea9fd75-b560-403c-84ff-cc2e56681ff3" /> |
| The icon, dark, 32 px | <img width="32" alt="Before: a coloured ring above a dish on indigo, 32 px" src="https://github.com/user-attachments/assets/f98a5b9b-2426-41d6-a033-d9c5c56e5a73" /> | <img width="32" alt="After: a glass ring with a bite, on an indigo grid, 32 px" src="https://github.com/user-attachments/assets/95f81bb3-dc11-46a9-a6bf-77c0fb8563a8" /> |
| Three seconds into a scan | <img width="400" alt="Before: 365 MB found so far, and Xcode DerivedData not started" src="https://github.com/user-attachments/assets/3ad39fd3-b626-45c0-a98a-64d47e16805c" /> | <img width="400" alt="After: 3.2 GB found so far, Xcode DerivedData's 2.8 GB in" src="https://github.com/user-attachments/assets/239d99a8-551f-4be4-a1cc-99b3d432fa2e" /> |
| node_modules folders, ten seconds in | <img width="400" alt="Before: node_modules folders says Measuring with no size" src="https://github.com/user-attachments/assets/26d9fb7d-a495-4fd5-bb35-7736d0da1b95" /> | <img width="400" alt="After: node_modules folders shows 537 MB while still measuring" src="https://github.com/user-attachments/assets/62c398bd-9851-4afc-b475-64f631dd487d" /> |
| The items list, mid-scan | <img width="400" alt="Before: the items being measured sit below the ones already measured" src="https://github.com/user-attachments/assets/5675ca4c-7d3a-4d1e-a430-274c753fb18c" /> | <img width="400" alt="After: the items being measured lead the list, counting up" src="https://github.com/user-attachments/assets/e4ab9d87-d125-452f-a969-42be41fe77ac" /> |
| Scan, in Spotlight | | <img width="400" alt="Spotlight lists the Scan action for scan" src="https://github.com/user-attachments/assets/eb714774-b468-4a5f-a9de-6d01a21a6087" /> |
| Get Reclaimable Space, in Spotlight | | <img width="400" alt="Spotlight lists the Get Reclaimable Space action for reclaimab" src="https://github.com/user-attachments/assets/66890386-bf6f-4b88-8d51-4c7d5509d82e" /> |
| Get Reclaimable Space's answer | | <img width="400" alt="Spotlight shows: Pengki can free 63.5 GB, from its scan just now." src="https://github.com/user-attachments/assets/883c000b-db6e-4dd0-93f6-92d1456cff5b" /> |
| Folders a clean couldn't delete | <img width="350" alt="Before: the alert lists three .build folders, each line naming only the folder" src="https://github.com/user-attachments/assets/1c4da68c-241d-4496-a9ac-e51ad213dc60" /> | <img width="350" alt="After: each line ends with why, such as something was still writing to it" src="https://github.com/user-attachments/assets/d4092c8f-8f8f-4d6d-8822-c15fcc020911" /> |
| The alert, 46 folders left alone | <img width="400" alt="Before: the alert lists all 46 folders and runs past the bottom of the screen, its OK button out of sight" src="https://github.com/user-attachments/assets/eb4fc23a-4c3b-4a09-b1b6-4d09ff26c3c9" /> | <img width="400" alt="After: the alert says SwiftPM .build folders: 46 folders were left alone, with Show All and OK" src="https://github.com/user-attachments/assets/9517dd19-8c64-418b-b58a-34a7766383e2" /> |
| Show All | | <img width="400" alt="Show All lists eight folders left alone, a blank line apart" src="https://github.com/user-attachments/assets/997646d2-1ce3-44cf-aa81-97a5a495f113" /> |
| Three folders left alone | <img width="400" alt="Before: three entries run together, each wrapping to three lines" src="https://github.com/user-attachments/assets/94ea8fde-d654-47f5-916e-0c684156cd94" /> | <img width="400" alt="After: the three entries a blank line apart" src="https://github.com/user-attachments/assets/49c8e48b-0d89-4a1f-b65f-4e38aa1ffb5b" /> |
| Folders a put back left in the Trash | <img width="400" alt="Before: a wrapped path reads as two folders" src="https://github.com/user-attachments/assets/ac94dba3-3416-462c-b6fe-6b5f086031c2" /> | <img width="400" alt="After: the folders a blank line apart, the wrapped path plainly one" src="https://github.com/user-attachments/assets/d1339d77-ffd3-491f-914a-075bbdfb3029" /> |
| A brew that never answers | <img width="400" alt="Before: 20 seconds in, Homebrew still measuring, 15 of 16 items measured" src="https://github.com/user-attachments/assets/ced85022-edfd-4a21-8215-e38f2b53f79a" /> | <img width="400" alt="After: a minute in, Homebrew's size unknown, scanned, 16 items" src="https://github.com/user-attachments/assets/ad068449-301e-4947-8098-b1475aebef7a" /> |

## 0.10.0

DevSweep is now Pengki, and updating renames the app where it is, keeping
its settings, its last scan and Open at login. The Simulators screen deletes
or erases the simulator you pick, and deletes every previews and tests
simulator at once, after asking. And the Overview reads better with Increase
Contrast, the keyboard and VoiceOver.

- DevSweep is now called Pengki, after the bamboo dustpan of Indonesia
  and Malaysia: in the menu bar, the window, About, notifications and
  Settings. The project is now at github.com/JaviLorbada/pengki, and the
  old links lead there.
- Updating from DevSweep renames the app's file to Pengki.app where it
  is, and opens it again, so nobody has to rename it; at login, it opens
  in the background, as before. Its settings, last scan, Open at login and
  the permissions macOS gave it carry over. Where it can't, such as in
  Applications on an account without admin rights, or beside another
  Pengki.app, the file stays DevSweep.app and the app works the same; it
  tries again at each launch.
- The command line tool is now called `pengki`, and its variables
  `PENGKI_PROJECT_DIRS` and `PENGKI_APPLICATIONS_DIRS`. The `DEVSWEEP_`
  ones still work. `Scripts/install-cli.sh` links `pengki` and removes the
  `devsweep` link it made before. If you copied `devsweep` from a
  release's zip, put the new zip's `pengki` in its place.
- The Simulators screen can delete the simulator you pick, after asking.
  The simulator and its apps and data go for good, skipping the Trash.
- The Simulators screen can also erase all content and settings of the
  simulator you pick, after asking. Its apps, data and settings go for
  good, and the device stays.
- Delete All, on the Simulators screen's previews and tests card, deletes
  every simulator Xcode made for previews and tests that's shut down,
  after asking. The sheet names the booted ones it leaves.
- With Increase Contrast on, the Overview's charts draw stronger: the
  ring's segments sit further apart, faded ones keep more of their color,
  each block gets a darker outline, and quieter text darkens.
- VoiceOver names the menu bar item, and says when an update waits. It
  reads each Overview row once, with its size and whether it's marked;
  pressing a row selects it, and Mark and Clean are its actions. In the
  inspector, the item and its sections are headings, and each line is
  read once, with its size and whether it's marked; VoiceOver's press
  ticks it, as Space does. The blocks chart reads its blocks as one
  group, largest first.
- Tab moves through the Overview's items, largest first, and the
  inspector follows the one focused; Space marks it. In the inspector, Tab
  stops at each line you can tick or open, and Space presses it.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The app menu | <img width="390" alt="Before: the app menu says About, Hide and Quit DevSweep Dev" src="https://github.com/user-attachments/assets/7db5a2d3-1d92-491e-9d4f-a92a078650ae" /> | <img width="390" alt="After: the app menu says About, Hide and Quit Pengki Dev" src="https://github.com/user-attachments/assets/e50cf5cf-2ce3-46f9-af99-d12c48d5aaca" /> |
| The menu bar | <img width="296" alt="Before: the menu bar panel says Open DevSweep" src="https://github.com/user-attachments/assets/c802768f-cf39-4302-b85b-72ddeb4e415e" /> | <img width="296" alt="After: the menu bar panel says Open Pengki" src="https://github.com/user-attachments/assets/64972cab-e982-4f15-86c9-99f24279ac66" /> |
| Deleting a simulator | <img width="400" alt="Before: the Simulators inspector, with no way to delete the simulator" src="https://github.com/user-attachments/assets/e8ce5c58-52b5-4c00-89c9-2b25951f8303" /> | <img width="400" alt="After: the Simulators inspector with Delete Simulator" src="https://github.com/user-attachments/assets/15d43d3e-9064-41a9-afd8-78b2235b39c1" /> |
| Deleting a simulator, the question | | <img width="300" alt="The question before deleting: the simulator, its apps and data go for good" src="https://github.com/user-attachments/assets/33ae0e59-8c8d-46ed-ba5d-4740220a2ae0" /> |
| Erasing a simulator | <img width="400" alt="Before: the Simulators inspector with Delete Simulator only" src="https://github.com/user-attachments/assets/9b59b427-583b-4b91-99cb-4a6ea0ab1491" /> | <img width="400" alt="After: Erase All Content and Settings above Delete Simulator" src="https://github.com/user-attachments/assets/4ed69e74-234b-457b-a77b-ade1671166b7" /> |
| Erasing a simulator, the question | | <img width="300" alt="The question before erasing: its apps, their data and its settings go, and the simulator stays" src="https://github.com/user-attachments/assets/7987175f-061a-47db-a4ae-cd06d0ab41b2" /> |
| Delete All, on the previews and tests card | <img width="400" alt="Before: the Previews and tests card with no Delete All" src="https://github.com/user-attachments/assets/9fb094e4-5002-4b14-a1a6-eebdb1a6d1b4" /> | <img width="400" alt="After: the Previews and tests card with Delete All in its title line" src="https://github.com/user-attachments/assets/f7429713-84b1-4f49-b20b-9e39c6efe25a" /> |
| Delete All, the question | | <img width="300" alt="The question before deleting 3 simulators for previews and tests, 5.7 GB" src="https://github.com/user-attachments/assets/9da8b09a-0376-4f11-a1fe-4ce7356f0000" /> |
| The ring, with Increase Contrast | <img width="400" alt="Before: the unselected segments faded, thin gaps, gray captions" src="https://github.com/user-attachments/assets/922061b9-f1aa-4fa7-ba14-f4274b972b71" /> | <img width="400" alt="After: the unselected segments keep more color, wider gaps, lighter captions" src="https://github.com/user-attachments/assets/bf526915-eb5e-4cda-babe-f61e0af1882c" /> |
| The blocks, with Increase Contrast | <img width="400" alt="Before: faint edges in each block's own hue" src="https://github.com/user-attachments/assets/c00619b3-343a-4d33-b25d-543aeb611b91" /> | <img width="400" alt="After: each block outlined a shade darker than its color, darker captions" src="https://github.com/user-attachments/assets/9b4e7b1c-c02a-49df-842b-ef1e8c031974" /> |
| Tab, five times from the sidebar | <img width="400" alt="Before: focus stays in the sidebar" src="https://github.com/user-attachments/assets/2d12da78-a0f2-4b85-83a3-8ef64fc5346b" /> | <img width="400" alt="After: the fifth row selected, the inspector following" src="https://github.com/user-attachments/assets/008f5b02-a797-4ecb-aff4-460badc709bf" /> |

## 0.9.0

A Simulators screen lists every simulator, and flags the ones you no longer
use. The compilation caches and package checkouts that Xcode builds can
share outside DerivedData show up, to clean like the rest. And an update
found as DevSweep opens waits in the menu bar.

- A Simulators screen, under Xcode in the sidebar, lists every simulator
  with its runtime, state, size and last use, and flags the ones unused for
  as long as Settings says, as it flags runtimes. The ones Xcode makes for
  SwiftUI previews and for running tests in parallel are listed apart, and
  the ones whose runtime is gone are marked, with what removes them. The
  screen only lists them: nothing is erased or deleted.
- The compilation caches Xcode builds can share outside DerivedData, in
  `~/Library/Caches`, show in the Overview and the report.
- Shared package checkouts outside DerivedData appear in the report and under
  Swift packages in the Overview.
- An update the automatic check finds waits as the menu bar item's dot even
  right after DevSweep opens, as at login, instead of opening its window.
- Automatic checks look every six hours instead of once a day, so an
  update's dot shows soon after its release.
- Free space shows the disk's free blocks instead of 0 KB when macOS
  doesn't report it.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The Simulators screen | | <img width="400" alt="The Simulators screen, with iPhone Air flagged as unused, two simulators marked runtime gone, and the Previews and tests card" src="https://github.com/user-attachments/assets/afab6f94-1698-4efb-840d-3035658c83db" /> |
| A shared compilation cache | <img width="400" alt="Before: the Overview, with no shared compilation cache listed" src="https://github.com/user-attachments/assets/3e00fcac-d3a1-4cea-97d6-c92a3c6b633c" /> | <img width="400" alt="After: the Overview lists the shared Xcode compilation cache, and its inspector the folder it found" src="https://github.com/user-attachments/assets/c20a7af8-1f5e-476e-b717-8fb7baa50017" /> |
| Shared package checkouts | <img width="400" alt="Before: the Overview, with no shared package checkouts listed" src="https://github.com/user-attachments/assets/c20a7af8-1f5e-476e-b717-8fb7baa50017" /> | <img width="400" alt="After: the Overview lists the shared package checkouts under Swift packages, and its inspector the folder it found" src="https://github.com/user-attachments/assets/f21507d9-b1e5-47dc-92de-59305e70eee3" /> |
| An update found right after DevSweep opens | <img width="400" alt="Before: Sparkle's window, opened on its own: DevSweep 0.8.1 is now available, you have 0.8.0" src="https://github.com/user-attachments/assets/65462b0e-e772-4d06-9d0a-6c38538db197" /> | <img width="396" alt="The menu bar item with an update waiting, in dark and light menu bars: an orange dot in the middle of the ring" src="https://github.com/user-attachments/assets/5930f9fc-ee40-4994-bba6-da7e6dad3181" /> |
| Settings, General | <img width="300" alt="Before: Settings' General tab says DevSweep checks for updates once a day" src="https://github.com/user-attachments/assets/cd4445ea-0e90-42a4-8d16-fa15a69006ce" /> | <img width="300" alt="After: Settings' General tab says DevSweep checks for updates every six hours" src="https://github.com/user-attachments/assets/fab2fbb9-478d-43cf-afae-d2d40fb04a69" /> |
| Free space macOS doesn't report, in the window | <img width="233" alt="Before: the window's footer shows 0 KB free" src="https://github.com/user-attachments/assets/f5108f6f-31c1-4eb9-b4b2-75090c9a876e" /> | <img width="233" alt="After: the window's footer shows 127.9 GB free" src="https://github.com/user-attachments/assets/e0418fde-4ac6-4271-96fd-b7581e403bd2" /> |
| Free space macOS doesn't report, in the menu bar | <img width="296" alt="Before: the menu bar panel shows 0 KB free" src="https://github.com/user-attachments/assets/e2b8c903-041d-4ce9-b091-22291df5e32b" /> | <img width="296" alt="After: the menu bar panel shows 127.9 GB free" src="https://github.com/user-attachments/assets/11b49213-77d7-4c0b-8682-6f4fe140fe6b" /> |

## 0.8.1

A build folder kept because it holds a git repository no longer hides in
the scan's notes: the app counts it, warns at its row and lists it under
Kept. And a `.build` with Xcode's DerivedData deeper inside is listed again.

- A build folder that holds a git repository no longer hides in the scan's
  notes: the app counts it, with a yellow warning under its item's row, and
  the inspector lists it under Kept, with its size and the repository
  inside it. A clean that takes one asks first, even to the Trash, and an
  item holding one never starts ticked. The command line still keeps it.
- The scan's notes stand out in yellow.
- A `.build` folder with Xcode's DerivedData deeper inside it, where a
  build script can put it, no longer counts as holding a git repository.
  The package clones Xcode keeps there come back when it resolves the
  packages, so the folder is listed, and cleaned, like any other.

### Before and after

| | Before | After |
|---|:---:|:---:|
| A build folder kept for a git repository | <img width="400" alt="Before: Cargo target folders reads none, and its inspector 0 KB, nothing to clean" src="https://github.com/user-attachments/assets/174eeee2-c9d9-4284-95dd-8b47169e8c3c" /> | <img width="400" alt="After: Cargo target folders reads 1 kept, and its inspector lists ferris under Kept, 8 MB, ticked, with Clean 1 folder, 8 MB" src="https://github.com/user-attachments/assets/c90f1ff1-016d-46c6-86b4-84860cca3654" /> |
| Kept, in the inspector | <img width="400" alt="Before: node_modules lists two folders, and nothing says dashboard's was kept" src="https://github.com/user-attachments/assets/a4097ad7-28e0-4cfc-ba43-0ce4ed933634" /> | <img width="400" alt="After: node_modules lists two folders, then dashboard under Kept, 5 MB, holding a git repository, chart-kit" src="https://github.com/user-attachments/assets/8f30f25c-7bc3-41fc-90d6-1feb1d2cc5ca" /> |
| A kept folder, counted and warned at its row | <img width="400" alt="Before: node_modules counts 25 MB, with dashboard's 5 MB left out, and 3 grey notes from the scan" src="https://github.com/user-attachments/assets/2ca7cf24-873a-4912-b236-e5a1ab01cd31" /> | <img width="400" alt="After: node_modules counts 30 MB, with a yellow line saying dashboard/node_modules has a git repository, and 1 yellow note" src="https://github.com/user-attachments/assets/918bd365-3def-4791-9275-49b7dd2c92c3" /> |
| A kept target folder, counted | <img width="400" alt="Before: Cargo target folders reads 1 kept, and its inspector 0 KB, nothing to clean" src="https://github.com/user-attachments/assets/897f0bc2-1474-4557-b34e-3fc4e081c15e" /> | <img width="400" alt="After: Cargo target folders counts 8 MB, with a yellow line saying ferris/target has a git repository" src="https://github.com/user-attachments/assets/44ff5b46-4fbe-406c-8f34-eaa4904dc6e3" /> |
| The menu bar panel's totals | <img width="296" alt="Before: the menu bar panel, npm 39 MB, Other tools 18 MB, 283 MB reclaimable" src="https://github.com/user-attachments/assets/d64009cd-1635-4d89-8d48-a1f66f50446a" /> | <img width="296" alt="After: the menu bar panel counts the kept folders, npm 44 MB, Other tools 26 MB, 296 MB reclaimable" src="https://github.com/user-attachments/assets/aa557648-9258-423b-8c21-6c35cfb33df8" /> |
| A `.build` with Xcode's DerivedData deeper inside | <img width="400" alt="Before: SwiftPM .build folders (5) with a yellow warning that Lantern/.build has a git repository, and Lantern under Kept" src="https://github.com/user-attachments/assets/843f17b7-bf8e-46c0-b9de-6c1de09031a5" /> | <img width="400" alt="After: SwiftPM .build folders (5) ticked, with Lantern's .build under Folders at 14 MB and no warning" src="https://github.com/user-attachments/assets/b57f01a3-c02f-45c7-9854-bbf3116943ad" /> |

## 0.8.0

DevSweep can live in the menu bar alone now: out of the Dock, started when
you log in, with updates waiting in its menu bar item. And a `.build` folder
Xcode builds into is listed again.

- Settings > General has Show in Dock. Turned off, DevSweep leaves the
  Dock and the app switcher when its windows close, and its menu bar item
  opens it again.
- Settings > General has Open at login. Turned on, DevSweep starts when
  you log in, without its window or taking the front, and waits in the
  menu bar, out of the Dock with Show in Dock off, so its daily scan
  carries on after a restart. macOS keeps the setting: Login Items in
  System Settings changes it too.
- The menu bar item's panel lists About and Check for Updates…, then
  Settings…, then Quit, grouped as in a menu, so a DevSweep out of the
  Dock needs no window to reach them.
- An update the daily check finds no longer opens behind other apps: an
  orange dot sits in the menu bar item's ring, and the same dot leads
  Update Available… at the top of its panel, which brings the update up.
  Once an automatic download is done, the row reads Install Update and
  Relaunch, and installs it. Without the menu bar item, the update window
  opens as before.
- A `.build` folder Xcode builds into, with `-derivedDataPath .build`, is
  listed again. Since 0.7.1 the package clones Xcode keeps in its
  `SourcePackages` kept the whole folder, as if they were work of your own.

### Before and after

| | Before | After |
|---|:---:|:---:|
| Show in Dock, in Settings > General | <img width="400" alt="Settings' General tab before: Show in menu bar on its own" src="https://github.com/user-attachments/assets/7ff678cd-c8a3-49a4-8b35-3b240836af76" /> | <img width="400" alt="Settings' General tab after: Show in Dock under Show in menu bar" src="https://github.com/user-attachments/assets/50492ebb-057b-4052-b337-5d1703a330cb" /> |
| Open at login, in Settings > General | <img width="400" alt="Settings' General tab before: Show in menu bar and Show in Dock" src="https://github.com/user-attachments/assets/b6c4f6a6-1a8c-4022-bc21-202716158554" /> | <img width="400" alt="Settings' General tab after: Open at login under Show in Dock" src="https://github.com/user-attachments/assets/27c52338-1393-4720-a56a-e54a0205824b" /> |
| Open at login, waiting on approval | | <img width="400" alt="Settings' General tab while macOS waits on approval for Open at login, with an Open Login Items button" src="https://github.com/user-attachments/assets/a24df642-dee8-4fa9-898c-d50e14c501c5" /> |
| The menu bar panel | <img width="296" alt="The menu bar panel before: Scan Now and Open DevSweep at the bottom, and nothing under them" src="https://github.com/user-attachments/assets/43b548f6-257c-43e2-836a-36a632b77501" /> | <img width="296" alt="The menu bar panel after: About DevSweep and Check for Updates…, then Settings…, then Quit DevSweep, with separators between the groups" src="https://github.com/user-attachments/assets/fa4233bb-1f6f-4d13-a443-fa86d35776cb" /> |
| The menu bar item, with an update waiting | <img width="400" alt="The menu bar item before, in dark and light menu bars: the ring and the free space" src="https://github.com/user-attachments/assets/4f27d0c3-dd11-4654-acaf-cde9661f658b" /> | <img width="396" alt="The menu bar item with an update waiting, in dark and light menu bars: an orange dot in the middle of the ring" src="https://github.com/user-attachments/assets/5930f9fc-ee40-4994-bba6-da7e6dad3181" /> |
| An update found | | <img width="296" alt="The menu bar panel with an update found: the orange dot leads Update Available…, in its own group at the top" src="https://github.com/user-attachments/assets/93c0211e-cd2e-4ef1-938f-d4a1f521022a" /> |
| An update downloaded | | <img width="296" alt="The menu bar panel with an update downloaded: the orange dot leads Install Update and Relaunch, in its own group at the top" src="https://github.com/user-attachments/assets/f57265cc-ae23-4ad6-bb53-efd9c78d83f7" /> |
| A `.build` Xcode builds into | <img width="400" alt="Before: SwiftPM .build folders (4), without Compass, and 1 note from the scan" src="https://github.com/user-attachments/assets/0000081b-959f-4ecd-9e7a-92f90003cbf2" /> | <img width="400" alt="After: SwiftPM .build folders (5), with Compass's .build at 10 MB, and no note" src="https://github.com/user-attachments/assets/796f8a29-9d18-4f30-ae5e-cd66eae90370" /> |

## 0.7.1

Project build folders that hold work of their own stay where they are.

- A build folder that holds a git repository, like a dependency cloned
  into `node_modules`, is kept with a warning. Your project's repository
  ignores the folder, so it can't see that clone's edits or commits.
  SwiftPM's own clones in `.build/checkouts` and `.build/repositories`,
  and in `.build/index-build` where SourceKit-LSP indexes, don't count:
  `swift package resolve` clones them again.

### Before and after

| | Before | After |
|---|:---:|:---:|
| A `node_modules` with a git repository | <img width="400" alt="Before: node_modules folders (3), the dashboard's included, and no note" src="https://github.com/user-attachments/assets/cc54bd66-31fb-48e3-b7a6-f6492b50eded" /> | <img width="400" alt="After: node_modules folders (2), and a note that the dashboard's node_modules holds a git repository" src="https://github.com/user-attachments/assets/44c13331-2b86-435d-adeb-6c6e90ff2242" /> |

## 0.7.0

DevSweep updates itself from this version on, and finds your projects'
`node_modules`, Pods and Cargo `target` folders. Download this one by hand:
the versions before it have no updater.

- Help > Report a Problem… and Suggest an Idea… open the issue forms on
  GitHub in your browser, with DevSweep's version filled in, and for a
  problem the macOS version too. DevSweep sends nothing itself: you read
  the form and decide whether to submit it.
- `devsweep --version` prints the version and build, as the About window
  writes them, for the bug form's "DevSweep version".
- The app updates itself. Check for Updates… in the DevSweep menu looks
  for a new version, and on its second launch DevSweep asks whether to
  look once a day; Settings > General changes that later, and whether
  updates also install on their own. The update check asks GitHub for the
  latest release, sending only the app's version, and it is the only
  connection DevSweep makes. Versions before this one have no updater:
  download this one by hand, and it updates itself from here on.
- Settings resizes from its edges, and opens tall enough to show General
  whole. A tab taller than the window scrolls, as before.
- Three more items, listed and cleaned per project like `.build` folders:
  `node_modules` next to a `package.json`, CocoaPods' `Pods` next to a
  `Podfile.lock`, and Cargo's `target` next to a `Cargo.toml`. Folders git
  tracks stay. A build folder inside another, like a `node_modules` in
  Gradle's `build` folder, counts as part of the outer one, so nothing is
  counted twice. The app never ticks them on its own; `devsweep --run`
  deletes them with the rest unless you `--skip` them.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The overview | <img width="400" alt="Before: the overview with 11 items" src="https://github.com/user-attachments/assets/f7037bb1-a799-414e-ad79-7f6cb99735a5" /> | <img width="400" alt="After: 14 items, with node_modules folders third biggest and unticked" src="https://github.com/user-attachments/assets/2e2d07fa-f8bb-4f1f-b308-21bf3923d8ed" /> |
| Settings > General | <img width="300" alt="Settings' General tab before the updater" src="https://github.com/user-attachments/assets/553fee22-a17e-4682-a3f0-b739e171c855" /> | <img width="300" alt="Settings' General tab with the daily check for updates on" src="https://github.com/user-attachments/assets/c897839b-7695-4002-a00a-3d650adc309b" /> |
| Settings, as it opens | <img width="400" alt="Before: Settings' General tab as it opens, cut off after Show in menu bar" src="https://github.com/user-attachments/assets/12b7f377-fb2f-40c9-8127-d92dca7b3df9" /> | <img width="400" alt="After: Settings' General tab as it opens, tall enough to show the whole tab, down to the update settings" src="https://github.com/user-attachments/assets/73d29eee-96e1-4bab-876c-744b61b3c05b" /> |
| The second launch | | <img width="420" alt="DevSweep asks whether to check for updates automatically" src="https://github.com/user-attachments/assets/d762682c-0f3a-4d6a-9770-b85f34b3dad1" /> |
| The Help menu | <img width="311" alt="The Help menu before: DevSweep on GitHub, Report a Problem and Support DevSweep" src="https://github.com/user-attachments/assets/cf8b446e-ffa3-4a03-91aa-49c3ec5c6425" /> | <img width="311" alt="The Help menu after: DevSweep on GitHub, Report a Problem…, Suggest an Idea… and Support DevSweep" src="https://github.com/user-attachments/assets/791d6cf0-bf03-4b54-b354-57ef2a01f3aa" /> |
| `devsweep --version` | <img width="400" alt="Before: devsweep --version is an unknown option" src="https://github.com/user-attachments/assets/f9145bbf-b100-46fb-8a12-54a670002347" /> | <img width="363" alt="After: devsweep --version prints devsweep 0.6.0 (202611141450)" src="https://github.com/user-attachments/assets/ec2f1b58-7f25-4ae0-8c59-34dfd0e6d4a4" /> |

## 0.6.0

A new icon, and one way of counting everywhere: simulator runtimes with
the download macOS keeps for them, and the command line as the app counts.

- A new icon: DevSweep's ring of caches floating over a frosted dish, in
  light and dark versions that follow the icon style you choose in macOS 26.
- A simulator runtime's size counts the download macOS keeps for it, which
  removing the runtime removes too: an older runtime such as iOS 18.5 can
  take twice what simctl says. The inspector shows both parts, and the
  command line counts it too.
- The command line writes sizes and free space as the app and Finder do: in
  thousands, rounded, and free space with what macOS frees on its own. Its
  numbers now match the app's. Run as `devclean` it still matches the bash
  script, which counts the same way now.

### Before and after

| | Before | After |
|---|:---:|:---:|
| The icon | | <img width="256" alt="The new icon: DevSweep's five-colour ring floating over a frosted glass dish, on a porcelain tile" src="https://github.com/user-attachments/assets/1b36655c-1321-4840-9b5a-38ecf72e9150" /> |
| A simulator runtime | <img width="400" alt="Before: iOS 18.5 at 8.2 GB, 21.4 GB in 3 runtimes, and no Size section in the inspector" src="https://github.com/user-attachments/assets/3642cdc6-76cf-410d-900e-02b65d88bcbf" /> | <img width="400" alt="After: iOS 18.5 at 17.3 GB, 30.5 GB in 3 runtimes, and the inspector's Size section: 8.2 GB is the runtime, and 9.1 GB a download macOS keeps for it" src="https://github.com/user-attachments/assets/51359311-28f2-4031-828e-04de01bee4a9" /> |
| The command line | <img width="400" alt="Before: sizes in 1024s, DerivedData 18.5 GB, Total 33.5 GB, Free space now 320.2 GB" src="https://github.com/user-attachments/assets/eb42e326-7e98-49df-a4fe-8c6e25127984" /> | <img width="400" alt="After: sizes in thousands, DerivedData 20.2 GB, Total 36.3 GB, Free space now 354.2 GB, as the app shows them" src="https://github.com/user-attachments/assets/b12a4ae6-d516-430c-b1fe-7273aa9b2418" /> |

## 0.5.1

The app's numbers now match your Mac's.

- The app writes sizes as Finder and System Settings do, in thousands and
  rounded, so its numbers match the Mac's: a 1 TB disk reads 995 GB, not
  926 GB. The DerivedData growth threshold counts the same way. `devsweep`
  keeps the bash script's report, in 1024s.
- Free space is what Finder and System Settings show: it counts the space
  macOS frees on its own, such as local snapshots, and the menu reads
  "337.6 GB free of 995 GB".

### Before and after

| | Before | After |
|---|:---:|:---:|
| The menu bar | <img width="296" alt="Before: the menu bar reads 381.7 GB, and the panel 381.7 GB free" src="https://github.com/user-attachments/assets/a8d218cc-b7f2-4969-bb42-65e665afc9ae" /> | <img width="296" alt="After: the menu bar reads 389.0 GB, and the panel 389.0 GB free of 995 GB" src="https://github.com/user-attachments/assets/8e7781d5-42cc-4e60-bd08-674389f71b89" /> |

## 0.5.0

The first public release. DevSweep shows how much space developer caches
take up on your Mac, from Xcode's DerivedData and old Device Support to
simulators, SwiftPM, Homebrew, npm and Gradle, and cleans what you choose:
to the Trash by default, so anything can be put back. It's a window, a menu
bar item and a command line tool, `devsweep`.

### Highlights
- See where the space went, as a ring or as blocks, and clean what you mark,
  with Put Back.
- Clean part of an item: tick single DerivedData projects or build folders
  in the inspector, and keep the rest.
- See what DevSweep won't clean for you: installed Xcodes, simulator
  runtimes, Android Studio's files and git worktrees, with their sizes and
  what looks unused. A worktree can be removed when nothing in it would be
  lost.
- A menu bar item with the free space, a daily scan, and a notification when
  DerivedData grows past a threshold.
- `devsweep` reports the same items in the terminal, and cleans them with
  `--run`.

### Since 0.1.4
- Cleaning tool caches keeps Playwright MCP's logged-in browser profiles,
  which older versions kept in Playwright's cache folder; only the browsers
  go.
- Each of the three Android screens keeps its own selection.
- Put Back waits while a clean is running.
- The daily scan waits while a clean is asking you something. If a scan
  starts before you answer anyway, nothing is cleaned and the window says so.
- Worktree paths show correctly when your home folder is reached through a
  symlink and its real name has a letter like ö.

### For developers
- The app is split into a view model per screen, four shared models, plain
  values for the numbers and wording, and a coordinator that builds them.
  [docs/architecture.md](docs/architecture.md) draws it.
- Building DevSweep needs Xcode 27 or newer; CI and releases build with
  Xcode 27.2.

## 0.1.4

Preview, November 5, 2026.

- Worktrees are also found through a folder where a tool keeps them: add
  that folder as a project folder, and each worktree in it leads back to its
  repository, wherever that is.
- With no worktrees found, the Worktrees screen says where it looked.

## 0.1.3

Preview, November 4, 2026.

- Deleting for good is about twice as fast on a large DerivedData folder:
  four threads, removing files in the order APFS frees them fastest.
- While an item is deleted for good, its size counts down, and Scan Again
  waits until it's done.
- In the inspector, tick single DerivedData projects or its shared caches,
  or single SwiftPM, Xcode and Gradle build folders, and clean just those,
  with Put Back from the Trash. A project can go while Xcode is open, after
  a question.
- Polish: the panels' controls sit further in from the edges, the hidden
  sidebar's toggle is a plain icon with the title under it, and the main
  buttons' labels are easier to read.

## 0.1.2

Preview, October 30, 2026.

- The sidebar shows how much worktrees can free, and the Worktrees screen
  says how much stays because it holds work.
- The About window shows the right version again.

## 0.1.1

Preview, October 30, 2026. Its About window says 0.1.0.

- A Worktrees screen for the git worktrees of the repositories in your
  project folders, with their size, branch and last commit. It removes one
  only when you ask, with git, and only when nothing in it would be lost;
  the branch stays.
- `devsweep` lists the same worktrees, with the command that removes each.

## 0.1.0

Preview, October 25, 2026. The first build.

### App
- A window that scans your home folder for developer caches, charts them
  as a ring or as blocks, and cleans what you mark: to the Trash by default,
  with Put Back.
- An inspector that says where each item lives, what cleaning it does, and
  what's inside. In a narrow window it floats over the list.
- Lists, without cleaning, installed Xcodes, simulator runtimes, and what
  Android Studio keeps: its installs, the SDK, emulators and Gradle's caches.
- Settings for project folders, items to skip, when something counts as
  unused, how cleaning starts out, and scanning on launch.
- A menu bar item with the free space and a daily scan while the app runs,
  and a notification when DerivedData grows past a threshold.
- Keyboard shortcuts: ⌘1 and ⌘2 for the ring and blocks, ⌥⌘I for the
  inspector, ⌘R to scan again.
- An About window with the version, the license, and where to sponsor or tip.

### Command line
- `devsweep`, a Swift port of the bash script `devclean`, with the same
  flags and safety rules. Run under the script's name, it prints the same
  output, byte for byte.

# Design

How the app uses color and motion. [architecture.md](architecture.md) has how
it's built.

## Families and colors

Five families, five hues: past about seven colors, neighbours stop being told
apart. A family's items are steps of its hue, from darker to lighter, largest
first in a typical home folder. An item added later takes a darker step, so
the others keep their colors. Every step clears 2:1 on the card, and a test
holds them to it. Some light ones are below 3:1 on white, which is fine only
because the legend names every family and the list every item.

These colors are for marks only: dots, rings, bars and cells, never a
status. Everything else uses system materials, semantic colors and the
status colors below. Muted text has its own color, 4.5:1 or more on the
panels and cards, and 7:1 or more with Increase Contrast.

The menu bar panel is glass, which takes on what is behind it: over a white
window in the dark, or a black one in the light, it turns a middle gray that no
muted text reads on. So `PanelGround` lays the window's panel color over it, at
60 percent, or whole with Increase Contrast, and muted text there is a step
stronger. That clears the same 4.5:1 and 7:1, whatever is behind.

With Increase Contrast on, `ChartContrast` draws the charts stronger: faded
segments (not selected, waiting, measuring, not measured, cleaned) keep
more of their color, the ring's segments sit further apart, and each block
takes an edge in a darker shade of its hue, or a lighter one in the dark,
3:1 or more against the card.

| Family | Dark | Light | Items, darker to lighter |
|---|---|---|---|
| Xcode | `#3987E5` | `#2A78D6` | Shared compilation cache, DerivedData, Old Device Support, Simulators, Xcode build folders, Device install cache |
| Swift packages | `#D95926` | `#EB6834` | Shared package checkouts, SwiftPM package cache, `.build` folders |
| Homebrew | `#199E70` | `#1BAF7A` | Homebrew |
| npm | `#C98500` | `#EDA100` | `node_modules` folders, npm cache |
| Other tools | `#D55181` | `#E87BA4` | Cargo `target` folders, Pods folders, Tool caches, Gradle build folders |

The per-item steps are in `Sources/PengkiApp/Views/Style/Palette.swift`.

## The sidebar's columns

Four lines, and nothing starts anywhere else: the headers, the groups' arrows
and the disk meter; the marks, a dot or an icon, centered; the names; and the
sizes' trailing edge. Rows are `Label`s, so macOS sets the columns, at each of
System Settings' three sidebar icon sizes. What is inside a group starts where
the group's name does: `SidebarRowView` takes back the 12 points the list
would move it, and a test measures it at each size.

No name is cut, whatever its size says. From a window 720 points wide each has
one line beside a size up to 99.9 GB; with less room a long name takes two.
The size stays on the first, where macOS keeps the dot. The chosen row is
bolder, and each row has room for that, so none grows as it is chosen. The
disk's free space goes under its name when both don't fit on a line.

The disk meter is the list's bar (`safeAreaBar`), as each panel's foot is. While
rows are under it, it has the hard scroll edge effect: it is bare text, and
through the soft one their names could be made out. With nothing there it has
the automatic one, which draws no line.

## The header

One rule on every screen: the title and the status are one block beside the
controls, centered on their line and ending 24 points or more before the first,
so no words go under a control. That line is the middle of the header, 64 points
tall (`WindowLayout.headerHeight`), so the status has as much room under it as
the title has over it. Every control is 28 points tall, symbols in the same 20
by 16 box, 18 from the header's top and foot, and the first card starts 18 under
it. A floating inspector starts a gap under the header.

A header picker's chosen segment is a gray capsule in the light appearance,
about 1.3:1 from its white track, and lighter glass in the dark one. In the
light it is a plain fill: there the glass draws white, whatever its tint. With
Increase Contrast it takes an edge, 3:1 or more.

With less room the status drops whole sentences, the last first, so each is
written with what matters most at its start, and that sentence stands alone. Its
tooltip and VoiceOver keep them all. The controls turn into symbols under 570
points, and a scan's bar goes under 640, which leaves the first sentence 212
points on the Overview, the screen with the most controls. The Worktrees
screen's project menu leaves as much, and never cuts a name: without room for
all of it the menu is a symbol, and the name is over the list, whole.
The symbol looks on while a project is chosen: white on the accent, as Clean is,
or on a selected row's gray in a window behind others.
The only project shown has no count there, since the status gives it.
Cleaned has one control, the days to look back, in words at every width, and
its status is whole beside them in the narrowest window.

While the sidebar is hidden the block starts after the window's controls, with
its title on their line. The header is as tall as ever, so nothing jumps.

## One cache on show

A cache in the sidebar is a screen, as the rows under it are: the row stays
selected, the title is its name, and the list has all its items and no other.
One with nothing to clean is listed too, and what Settings leaves out is named
under the list. The legend and the ring's inner circle open a cache as well,
and picking it there again goes back to them all. A block, or a segment of the
ring's outer circle, selects its item instead, and opens a cache only when
another one is on show. A legend never cuts a name: its rows start and end with
the bar above them, each name has one line in the narrowest window, and would
take two before it lost a letter. The charts still draw every cache, the one on show in
full and the others dimmed. On the selection's color a cache's dot turns
white, or Xcode's blue one would vanish on it.

Clean takes what is ticked in the list on show, and the footer says how many
more are ticked in other caches, in fewer words in a narrow window. Those stay
ticked, and stay. Mark all and Mark none keep to the list too.

## What was cleaned

One number, the chart it adds up and the caches, on one leading edge, with no
card around them. The caches are the chart's legend, so there is no other.
Pointing at a bar, or walking to it with the arrow keys, makes the number, the
dates and the caches that bar's, and dims the other bars to 0.3: nothing floats
over the chart, and nothing moves. A cache with nothing in that bar keeps its
place, with a dash.

The pieces go up in one order, npm, Xcode, Swift packages, Homebrew, the rest,
which isn't the sidebar's: Swift packages' orange and npm's amber are too alike
to touch. Big things that are in no cache come last, in gray. The two lines are at round amounts (`CleanedScale`), and the base
line has none.

The number is no surer than the record. A clean Pengki couldn't measure makes
it "At least", a damaged line in the record "About", and a line under the dates
says why. A day before the record began isn't a day with nothing cleaned: its
label is fainter, and it says so when pointed at. The record can't tell whether
the Trash was emptied, so the header says only that some may still be there.
With nothing cleaned it says what is counted instead: a title alone would stand
off the controls' line, and jump as the days change.

## The opened part

A folder opened from Biggest things is pointed out in its item's inspector until
another item is selected or it is gone: always listed, even past the five
largest, on the gray of a selected row in a window behind others, with "Opened
from Biggest things" under it. It is pointed out once: a folder that Where lists
too, by its size below. It isn't the selection color, which would read as
what Clean takes: only a tick says that, and while others are ticked the line
adds "not ticked". The inspector opens scrolled to it, all of it over the
button at the foot. Muted text on that gray is a step stronger, to stay at 4.5:1
or more. Opening one never changes a tick.

## What cleaning costs

In the inspector, What happens starts with what comes after cleaning the item,
in the primary text color: "Nothing to redo", "Rebuilds" or "Downloads again".
An item that mixes two takes the one with most of the wait, and one that may
have something to redo never says it has nothing. A build that holds Swift
packages rebuilds: they are copied from the SwiftPM cache, which itself says
"Downloads again". It is no status, so it has no color, badge or symbol. An
item with nothing to clean has none. The text under it says what else happens,
such as the packages a build fetches.

The rows don't say it: in a word or two with nothing around it, it wasn't clear
what it meant. Under its name an item has its last use and its cache, "used 3
days ago · Xcode", and a row too narrow for the cache leaves it out whole.

## The question before a clean

A sheet, so what goes can be read at a glance rather than as a paragraph. The
title says how much, the line under it where it goes and whether it can be put
back. Then a line for each cost, three at most, the dearest first: what goes,
largest first, by name up to three and past that two and how many more, with
its size, and under it in muted words "Downloads again when needed" or
"Rebuilds when needed". What its own tool removes is a line with the caution
sign while the rest goes to the Trash, "Can't be put back, but nothing uses
it"; with the Trash off nothing can be put back, so it says "Nothing to redo".
A folder with an Xcode archive has a line with that sign too, whatever the
Trash: "Building doesn't bring back what's archived inside".

What needs care comes after the costs, a sentence each beside the same sign: a
git repository that goes too, an Xcode archive, by its name and day, a folder
that just changed, so something may be building in it, or Xcode being open.
Its buttons follow the rule below: Clean is the main one, and Delete, with the
Trash off, is red.

The sheet is 420 points wide with 20 around it, 20 to the first line, 16
between lines and 24 to the buttons. Signs sit in a 20 by 16 box, so the words
line up. Quitting Xcode first stays an alert: it is one short question.

## The question before one big thing goes

What else is big goes one at a time, and its sheet has the same measures. The title
names the thing. The line under it says how much, in which folder, and that it can be
put back. Then a sentence beside the caution sign for each thing to know first: a
program that has it open, a cloud it goes from too, an app that loses what it keeps
there, a git repository or an Xcode archive that goes too, and a part that Pengki
couldn't look at. A library of Photos, Mail or Messages says what is in it, and that
Pengki can't tell whether iCloud still has it. None of them
stops anyone. Most things have none of these, so the sheet is often three lines.

It always goes to the Trash, whatever the Trash toggle says. So by the rule below,
Move to Trash is the main button, also under a warning.

Once it is in the Trash, its row keeps its place and its size, with a green dot, "In
Trash" and Put Back. The inspector has Put Back too, where Move to Trash was.

## The buttons of a question

A sheet takes its buttons from `QuestionButtonsView`, and an alert from
`AlertButtonsView`. Neither chooses a look: `QuestionAction` says whether what the
action takes can come back, and the look and the key follow from that.

| Button | Look | Key |
|---|---|---|
| The action, when what it takes can come back | The accent color, on the right | Return |
| The action, when what it takes is gone for good | Red, on the right | None: only a click, or Space while it has the focus |
| Cancel | Gray, left of the action | Escape |
| OK, when there is nothing to decide | The accent color, alone | Return |

- "Can come back" means from the Trash, by a new build or by a new download. When
  Pengki can't be sure, the action is gone for good.
- A warning over the buttons doesn't change them. The person asked for the action,
  so it is the main button, and the warning says what to check first.
- Cancel is never the main button. Apple's guidelines
  [say the same](https://developer.apple.com/design/human-interface-guidelines/alerts#Buttons).
- With Move to Trash off, a clean is red, also for caches that a build makes again:
  the person turned off the one way to put back a folder that went by mistake.
  A folder with an Xcode archive, or one Xcode didn't make, goes to the Trash all
  the same. A clean of only those keeps Clean as its main button.
- Clean stays the main button when simulators without a runtime, or Homebrew's old
  versions, go with the rest. The sheet says that those can't be put back.

macOS lays out and draws an alert, in its own colors. It gets the same roles and
keys. When its buttons don't fit side by side, macOS puts them one over the other,
with the main one at the top.

## Status colors

A status has one color, the same on every screen, so a badge, a dot or a
line of text says it before its words are read. The words always say it too,
for anyone the colors don't reach. Views take a status's color from
`StatusColor`, by what it means, and `make lint` stops a view that names a
hue. A better color changes in `StatusColor`, on every screen at once.
What a row's dot and bar say about a simulator, a worktree or another listed
thing is written once, in `StatusColor+Listed`, so it has the same dot in the
biggest things as on its own screen.

| Meaning | Color | Where |
|---|---|---|
| Active | The accent | A booted simulator, the selected Xcode, an item in use now |
| Nothing to flag | Gray, or muted words | The dot of anything listed with nothing flagged; an item used recently, in plain words |
| Flagged | Orange | Unused past Settings' "Flag as unused after", or a worktree without a commit that long, a simulator never used and made that long ago, a simulator whose runtime is gone, a runtime with no simulators, a gone project, an action that was blocked or failed, the waiting update's dot |
| Done | Green | "In Trash" and "Deleted" after a clean, "Cleaned" in the menu bar item's panel |
| Caution | Yellow | A folder that holds a git repository or an Xcode archive, one in a worktree that just changed, so a build may be running in it, the scan's notes |

A flag has one wording too. What went unused counts its days, "144 days
unused", in rows, inspectors and VoiceOver on every screen (`DaysUnused`),
and "144 days unchanged" where a change is all the date says. A simulator
never used says "never used", and its row says how long ago it was made. A folder that
changed too recently to count says when, "changed 20 minutes ago", and one with
an Xcode archive says so, "has an archive". Its size and its bar are gray beside
the ones that count, and its item's row says how much that is, "1.2 GB more not
counted yet", without the "yet" once an archive is in it.

Nothing to flag never sits on a badge, so a badge always says something: in
use, or worth a look. A flagged badge leads with a small flag, whether or not
Differentiate Without Color is on, and no other badge has a symbol, so its
color is never the only sign.

A row says how long ago, "used 4 months ago", in the same words on every screen
(`TimeAgo`). Its inspector has the exact day: "Last used on 2026-07-08, 98 days
ago" (`DatedUse`). A flag counts the days in both. Cleaned keeps its dates, since
it is about days, and a question names an Xcode archive by its day.

In a row too narrow for all it says, what the row is there for stays: the
flag's words, or what only a worktree has. What comes after them, such as a runtime,
goes first, whole once only a few letters of it would show. The name is never
cut: once it and the flag don't fit on one line, it takes the width, on as many
lines as it needs, and the flag goes under it, as an item's last use does on the
Overview. The row and its card grow with it. A long name without spaces breaks
where its parts meet, after a hyphen or a dot or before a capital
(`BreakableName`). The bar goes below 770 points and the date below 660.
A card's note goes under its title when it doesn't fit whole beside it.

The tick, the dot, the date, the bar, the size and the buttons are in the middle
of the row, however tall, in the lists of the screens. In Biggest things, and in
the inspector's lists, they are level with the name's first line, and stay there
when it takes more.

`BadgeColors` draws a badge's words halfway from its color to black, or to
white in the dark, on a light tint: 4.5:1 or more on the panels and cards
for every accent. On a selected row they turn white on a darker patch of the
selection, 4.5:1 or more on the system blue. With Increase Contrast all of
these are 7:1 or more, and the badge takes an edge, since a tint alone is
easy to lose.

Words with no badge under them, such as "144 days unused" beside a size or
"In Trash" at a row's end, take `StatusColor`'s `words`. In the light they are
as dark as a badge's, since the color itself is about 2:1 there; in the dark
they are the color, and on a selected row they are white. That is 4.5:1 or more,
and 7:1 with Increase Contrast. `make lint` stops words in the color itself.

Red is no status: nothing the app shows is that urgent, and orange already
asks for a look. Red says what a button does, not how something is: only a
question's button for what nothing brings back is red. The color is
`Palette.goneForGood`, the system's red a step darker, so its white label reads
at 4.5:1 or more. A view takes it from `QuestionAction` and never names it. The
destructive role isn't enough: in a sheet macOS leaves such a button gray.

## Motion

What starts moves for 0.25 seconds, and so do the progress line and what a
click selects or opens; what lands moves for 0.4, and so does a change of
chart. An item a clean starts on moves for 0.4 too, as it starts when the one
before it lands: SwiftUI draws the window once for both only when they move
alike. Nothing moves with SwiftUI's default spring: it looks done after half
a second, but draws the window again every frame for 0.8, which drops
frames. Three things differ on purpose: the chart picker's thumb, which can be
dragged, settles with a short spring of about half a second; a row being
measured pulses, 0.6 seconds each way; and the ring closes up after a clean
in 0.6 seconds, since every segment left slides at once, some of them a long
way round. With Reduce Motion on, nothing moves: what a clean takes fades
out of the ring instead of being eaten.

Only the ring's total rolls its digits, and during a clean only as each item
ends: while an item is deleted, the total counts down in place. The roll is
over in 0.43 seconds: it runs at twice its pace, as digits left to their own
take 0.95 whatever the duration says. Every other number changes at once,
even while the bar or the row beside it moves: rolling digits are drawn on
the CPU, every frame, and with one in each row and panel they were the
largest part of what a clean drew.

## The scan

Items fill in as they are measured. Unmeasured segments are drawn in a
faint tone so the ring is whole from the start; the total, the sidebar and
the disk meter count up live; the blocks slide into place over 0.4 seconds;
the rows being measured lead the list, so their counts show without
scrolling, pulse, and slide to their place by size once measured.

## A clean's bites

A clean eats the share of the segment that goes: all of it, or as much as the
ticked folders take, and at least one bite, however small they are. What
stays keeps its color, with the last bite's tooth marks on it until the ring
closes up. A folder that couldn't go, was already gone, or that the scan didn't
measure, as those Xcode didn't make, takes no bite.

The menu bar item's panel has the same bites, drawn 0.42 times as large, as its
ring is next to the window's: chunks, crumbs and how far they fly, so none falls
past the panel's edge. A piece there is a row, a whole cache, so its items go in
one run of bites. The panel moves to the Trash, which takes a moment, and the
bites go on after the clean for about a second; they never hold it up. Opened in
the middle of a clean, or after one, the panel shows what is left, and only the
bites still to come move.

In the blocks, the bites are mouthfuls from the top left corner in, about
eleven for a big block and one for a small one. The block's label goes as
they start, since that is where it is, and every block keeps its place until
the clean ends; then the rest close up as the ring does.

Each bite is felt as a light tick on a Force Touch trackpad, as the frame
that shows it is drawn: the generic pattern, since the others mean an
alignment or a level of pressure. Bites that catch up with a fast clean go
in faster than a hand can tell apart, so they are felt as a few ticks
rather than a buzz. A tick always has a bite to explain it: there is none
with Reduce Motion on, which fades what goes instead, none while the chart
is off screen, and none while another app or window is in front, where it
would come from nowhere. It has no setting of its own, as it follows Force
Click and haptic feedback in System Settings, and is felt only by a finger
resting on the trackpad.

A crunch can go with each tick, by the same rules. It is off until Settings
turns it on, since a sound reaches everyone in the room. It is a person
biting a crisp, recorded, in five takes so a run of bites doesn't repeat
itself, as loud as macOS's quieter alert sounds. Each starts right with the
bite, so it is heard as the bite is seen. macOS plays it as a sound effect:
at the alert volume, over whatever else plays, and silent with "Play user
interface sound effects" off in System Settings.

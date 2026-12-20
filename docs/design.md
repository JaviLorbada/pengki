# Design

How the app uses color and motion. The window itself is in the README's
screenshot, and [architecture.md](architecture.md) has how it's built.

## Families and colors

Five families, five hues; each family's items are steps of its hue, largest
first from darker to lighter. Items added to a family later took the darker
steps, so the ones already there kept their colors, and every family still
clears 2:1 at its faintest step on the card, in both appearances. Beyond about seven colors, neighbouring
classes stop being told apart. Colors are for marks only: dots, rings, bars
and cells, never a status. Everything else uses system materials, semantic
colors and the status colors below. Every
segment also has a labeled legend row and a table row, which is what makes
the three light hues below 3:1 on white acceptable. Muted text has its own
color, 4.6:1 or more on every surface.

With Increase Contrast on, `ChartContrast` draws the charts stronger: faded
segments (not selected, waiting, measuring, not measured, cleaned) keep
more of their color, the ring's segments sit further apart, and each block
takes an edge in a deeper shade of its hue, 3:1 or more against the card
even for the light hues. Muted text darkens to 7:1 or more.

| Family | Dark | Light | Items, darker to lighter |
|---|---|---|---|
| Xcode | `#3987E5` | `#2A78D6` | DerivedData, Old Device Support, Simulators, Xcode build folders, Device install cache |
| Swift packages | `#D95926` | `#EB6834` | SwiftPM package cache, `.build` folders |
| Homebrew | `#199E70` | `#1BAF7A` | Homebrew |
| npm | `#C98500` | `#EDA100` | `node_modules` folders, npm cache |
| Other tools | `#D55181` | `#E87BA4` | Cargo `target` folders, Pods folders, Tool caches, Gradle build folders |

The per-item steps are in `Sources/PengkiApp/Views/Style/Palette.swift`.

## Status colors

A status has one color, the same on every screen, so a badge, a dot or a
line of text says it before its words are read. Ask of any color what it
says at a glance; if two screens would answer differently, one of them is
wrong. Views take a status's color from `StatusColor`, by what it means,
and `make lint` stops a view that names a hue outright. A color that should
mean something new, or a better one, changes in `StatusColor` and so on
every screen at once. The words always say it too, for anyone the colors
don't reach.

| Meaning | Color | Where |
|---|---|---|
| Active | The accent | A booted simulator, the selected Xcode, an item in use now |
| Nothing to flag | Gray, or muted words | The dots of runtimes, simulators, worktrees and Xcodes with nothing flagged; an item used recently, in plain words |
| Flagged | Orange | Unused past Settings' "Flag as unused after", or a worktree without a commit that long, a simulator never used and made that long ago, a gone project, a worktree nothing keeps, an action that was blocked or failed, the waiting update's dot |
| Done | Green | "In Trash" and "Deleted" after a clean |
| Caution | Yellow | A folder that holds a git repository, the scan's notes |

A flag has one wording too. What went unused counts its days, "144 days
unused", in rows, inspectors and VoiceOver on every screen (`DaysUnused`),
and "144 days unchanged" where a change is all the date says. A simulator
never used says "never used", and its date says when it was made.

Nothing to flag never sits on a badge: its words stay plain and muted, so
a badge always says something, in use or worth a look.

A flagged badge leads with a small flag, so its color is never the only
sign, whether or not Differentiate Without Color is on. No other badge has
a symbol, so the flag alone tells it from a blue one.

`BadgeColors` draws a badge's words halfway from its color to black, or to
white in the dark, on a light tint: 4.5:1 or more on the panels and cards
for every accent, and on a selected row in the system blue. With Increase
Contrast they read at 7:1 or more there, on a deeper tint, and the badge
takes an edge, since a tint alone is easy to lose.

Red is no status: nothing the app shows is that urgent, and orange already
asks for a look. The family hues above are for chart marks only.

## Motion

What starts moves for 0.25 seconds, and so do the progress line and what a
click selects or opens; what lands moves for 0.4, and so does a change of
chart. Nothing moves with SwiftUI's default spring: it looks done after half
a second, but draws the window again every frame for 0.8, which drops
frames. Three things differ on purpose: the chart picker's thumb, which can be
dragged, settles with a short spring of about half a second; a row being
measured pulses, 0.6 seconds each way; and the ring closes up after a clean
in 0.6 seconds, since every segment left slides at once, some of them a long
way round. With Reduce Motion on, nothing moves: what a clean takes fades
out of the ring instead of being eaten.

Only the ring's total rolls its digits. Every other number changes at once,
even while the bar or the row beside it moves: rolling digits are drawn on
the CPU, every frame, and with one in each row and panel they were the
largest part of what a clean drew.

## The scan

Items fill in as they are measured. Unmeasured segments are drawn in a
faint tone so the ring is whole from the start; the total, the sidebar and
the disk meter count up live; the blocks slide into place over 0.4 seconds;
the rows being measured lead the list, so their counts show without
scrolling, pulse, and slide to their place by size once measured.

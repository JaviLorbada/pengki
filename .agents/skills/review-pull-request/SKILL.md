---
name: review-pull-request
description: Reads a pull request or a branch of this repository for what would hurt the person using Pengki, such as a wrong deletion, a count that lies, a race or a break of the architecture, and proves each finding before reporting it. Use it when asked to review or read a change here, and on your own diff when it changes what gets deleted or counted.
---

# Read a change here

You look for what the tests didn't see, and report only what you can show. Change
nothing, and post nothing on GitHub unless you were asked to.

## 1. Know what it promises

Read the description, the commits and the line in `changes`, then write down for
yourself what is different for the person using Pengki, and what must stay the same.

```bash
base=$(git merge-base origin/main HEAD)       # or the branch below, in a stack
git log --reverse --stat "$base..HEAD"
git diff "$base" HEAD
```

Read every changed function whole, in its file, with what calls it and what it
calls. Most bugs here sat in a caller that nobody changed.

## 2. Follow the bad days

AGENTS.md's Code Review Rules say what matters, in order. For each rule that the
change touches, walk these cases through the code, from the scan to the screen:

- **Between the scan and the clean:** the folder is gone, unreadable, replaced by
  a symlink, has grown, or git tracks it now.
- **Only some of it works:** one of three folders can't go, in an item with parts,
  without parts, and where several folders share one part. What does the row
  say, what is counted, what can be put back, what is saved for the next launch?
- **An answer that didn't come:** the command failed, timed out, was cancelled, or
  `lstat` failed for another reason than "not there". Where is that turned into
  "no" or "nothing"?
- **Twice, or late:** a second scan or clean starts before the first ends; a Put
  Back fails and is tried again; a result arrives after a cancel or a quit.
- **Odd disks:** loose files beside folders, no items, hundreds of items, letter
  case, a custom location, git variables in the environment.
- **The other callers:** `pengki`, `devclean`, whose output can't change, `--json`,
  the menu bar and a restored scan use the same kit.

Then go through the App architecture list, item by item, for the files changed.

## 3. Ask whether the tests would notice

For each promise from step 1, find the test that fails without the change. A test
that would pass either way, or checks its own fake, is a finding.

## 4. Prove it

For each suspicion, write the shortest failing test, in a throwaway worktree and
on the tests' fake home, or follow it line by line with real values: this input,
this branch, this wrong result. If it doesn't fail, drop it.

Run tests with `make test FILTER=<suite>`. Never run a clean outside the tests.

## 5. Report

The worst first, at most ten. For each one:

- what the person would see or lose, in a sentence;
- the steps, and `file:line`;
- **shown** by a failing test, or **read** in the code;
- whether this change made it, or it was there before;
- the smallest fix, in a line.

Leave out style, and anything `make lint` or `Scripts/check_branch.sh` says. Then
say what you read whole, what you skimmed, and what only a person at the Mac can
check. If you found nothing, say so.

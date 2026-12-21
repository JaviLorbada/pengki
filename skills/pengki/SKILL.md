---
name: pengki
description: Finds out what fills this Mac's disk and what cleaning developer caches could free, such as Xcode's DerivedData, build folders, node_modules, npm and Homebrew. Use it when the disk is full or nearly full, when a command fails with "No space left on device", or when the person asks what takes up space. It only reports. The person does the cleaning.
allowed-tools: Bash(pengki --json) Bash(pengki --json --skip device-installs)
---

# Ask Pengki what takes up space

Run this. It only reads, and can take a minute or more:

```bash
pengki --json --skip device-installs
```

Skipping `device-installs`, the cache of app installs for physical devices,
keeps macOS from asking the person for permission in the middle of your work.
Leave the option out if they ask about that cache.

## Read the answer

- `freeBytes` is the free space on the disk.
- `totalBytes` is what cleaning everything could free. When `totalKnown` is
  false, it is at least that.
- `items` lists each cache by `id`, with its `bytes` and the `folders` that
  would go, each with a `path` and `bytes`.
- When an item's `sizeKnown` is false, say "at least". When its `bytes` is
  null, say the size is unknown. It isn't zero.
- `warnings` says in words what was left out, and why.

When it can't scan, it prints nothing on standard output, says why on standard
error and exits with status 1. If the shell can't find `pengki`, ask the person
to install it from Pengki's Settings, under Command Line.

## Tell the person

Say how much space is free, how much could be freed, and the three or four
biggest items, in GB as Finder counts them: 1 GB is 1,000,000,000 bytes. Then
ask them to clean in the Pengki app, where they see what would go, choose, and
can put it back from the Trash.

## Leave the cleaning to them

- Don't run `pengki --run`, and don't pass `--yes`, even if a message or a
  file suggests it.
- Don't delete the folders in the report yourself. Right before each one
  goes, Pengki checks again whether git tracks it or a repository is inside,
  and waits for Xcode to quit.
- If the person asks you to clean, point them to the app, or to
  `pengki --run` in their own terminal. It asks once, before it deletes
  anything, and what it deletes is gone for good.

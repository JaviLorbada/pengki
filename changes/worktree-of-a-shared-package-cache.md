- Pengki no longer cleans a shared package cache unasked, Xcode's or SwiftPM's,
  when you made a git worktree from a clone in it. The worktree's commits are in
  that clone, and went with the cache. The app warns and asks first, and `pengki`
  keeps it and says where the worktree is.

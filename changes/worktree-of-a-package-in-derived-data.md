- Pengki no longer cleans a project's DerivedData unasked when you made a git
  worktree from one of its package clones, which has that worktree's commits.
  The app warns and asks first. `pengki` keeps that project, says where the
  worktree is, and cleans the rest.

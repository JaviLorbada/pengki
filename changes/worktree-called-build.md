- A git worktree called `build`, `target` or `node_modules` is no longer taken
  for a build folder. The app listed one inside a project, with a warning, and
  cleaning it took the whole worktree, with work you hadn't committed.

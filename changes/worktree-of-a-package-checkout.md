- Pengki no longer cleans a `.build` folder unasked when you made a git worktree
  from a package checkout in it. The worktree's commits are in that checkout,
  and went with the folder. The app warns and asks first, and `pengki` keeps it.

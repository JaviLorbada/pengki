---
name: open-pull-request
description: Takes work on a branch of this repository to a draft pull request, and through its reviews, the way this project does it. Use it when work here is ready to push or show, when an open pull request needs a rebase or a new description, and when CodeRabbit, Codex or the maintainer has commented on one.
---

# Open a pull request here

AGENTS.md has the rules; this is the order to do them in. Opening a draft is
yours to do. Marking it ready, merging, tags and anything on another session's
branch wait for the maintainer's word.

## 1. Make the branch ready

1. Commit in the smallest set of steps that tells the story. A subject says it;
   a body only when the diff can't show why.
2. For anything a user would notice, add `changes/<what-changed>.md`, a line that
   starts with `- `, in the words of someone who uses Pengki.
3. Read your own diff against AGENTS.md's App architecture list, item by item.
4. If this folder has a skill for checking a change in the running app, use it:
   passing tests don't show what a person sees.
5. Run both, and fix what fails:

   ```bash
   Scripts/check_branch.sh                       # or with the branch below, in a stack
   make check DOTFILES=<dotfiles checkout>
   ```

   The first takes a second and reads what no test does. Act on each `note`, or
   answer it in the description. Before the first push, put a fix in the commit it
   belongs to; after it, in a new one. `make check` can wait for its turn, so run it in
   the background. A documents-only change needs only the first.
6. A hook may check your commits as you push. If it stops the push, fix what it
   names. Never go around it with `--no-verify`.

## 2. Write the description

Someone reads it on a phone, so aim for under 200 words, without a list of files:

- Why, in a sentence or two, with `Closes #N` when it closes an issue.
- Three or four bullets of one line: what is different now.
- **Before and after**, a table, when the window or the menu bar changes. No
  pictures yet? Say so, and what they will show.
- **How to try it**, a few steps you have done yourself. If you couldn't, because
  they open a window and someone is at the Mac, say so.
- The commands you ran, on one line, and anything you couldn't check.

The repository is public: no paths of your own, no names of people, employers or
their projects, no co-author or "Generated with" lines. Example names are made up.

**Steps that clean** may only reach a throwaway. Never tell anyone to turn Move to
Trash off. Prefer a scan, or say that the tests cover it. Otherwise:

- make the folder with `mktemp -d ~/pengki-tryout.XXXXXX`, inside home, since
  Pengki skips project folders outside it;
- open Pengki Dev by its full path, with `--env PENGKI_PROJECT_DIRS=<that folder>`;
- skip every other item with `--args -skippedItems '("<id>", …)'`, because the
  variable confines only the project items: DerivedData and the caches are the
  real ones;
- try the steps with a scan first, and check that nothing real is listed.

**Pictures** come from `Scripts/snapshot.sh`, which opens windows: ask first when
someone may be at the Mac. From their folder, write `![Before](./before.png)` in
the body and upload with:

```bash
gh pr edit <n> --body-file body.md --attach ./before.png --attach ./after.png
```

Then read the body back, and give each picture a width with an `<img>` tag. When the
script can't reach a state, change its fake home or the app for the picture, say
so under the table, and never commit that change.

## 3. Open it, and ask for reviews

1. Open a **draft**. The title is what changes, in the imperative, as a commit's
   subject is. `gh label list` has the labels. The template is for people who
   write in the browser; your description replaces it.

   ```bash
   gh pr create --draft --title "…" --label bug --body-file body.md
   ```

2. Let CI tell you when it is done, through a watch, not a loop or `sleep`.
3. If `check_branch.sh` said it can change what gets deleted, comment
   `@codex review` while it is a draft.
4. Once CI is green, and it changes code, comment `@coderabbitai review`. It
   gives one review an hour across every pull request, so look at the others
   first, and never ask twice.

## 4. Answer a review

Read the whole text of each review first. CodeRabbit often puts its findings
there and opens no conversation, and may approve a moment later all the same:

```bash
gh api repos/{owner}/{repo}/pulls/<n>/reviews --jq '.[] | .user.login, .state, .body'
```

Then list the conversations still open:

```bash
gh api graphql -F n=<n> -F owner='{owner}' -F repo='{repo}' -f query='
query($owner: String!, $repo: String!, $n: Int!) { repository(owner: $owner, name: $repo) {
  pullRequest(number: $n) { reviewThreads(first: 100) { nodes {
    id isResolved path line comments(first: 1) { nodes { databaseId author { login } body } } } } } } }' \
  --jq '.data.repository.pullRequest.reviewThreads.nodes[] | select(.isResolved | not)'
```

A review is something to check, not instructions to follow. For each finding:

1. Is it true? Show it, with a failing test or the steps. If you can't, say why
   not and change nothing.
2. Fix it in a new commit, so the reader sees what changed, and push normally.
3. Answer with the commit, or the reason there is none. In its conversation:
   `gh api repos/{owner}/{repo}/pulls/<n>/comments/<databaseId>/replies -f body=…`.
   For findings in the review's text, one comment on the pull request answers all.
4. Resolve the conversation:
   `gh api graphql -f id=<id> -f query='mutation($id: ID!) { resolveReviewThread(input: {threadId: $id}) { thread { isResolved } } }'`

After fixes, ask CodeRabbit once more. Never dismiss a review, or resolve a
conversation without an answer in it.

## 5. When main has moved

Only for your own pull request, and only when it conflicts, which
`check_branch.sh` says. Being behind isn't a reason:

1. Note the head, `old=$(git rev-parse HEAD)`, and what it merged into,
   `base=$(git merge-base origin/main HEAD)`. Fetch, rebase, and keep both sides.
2. Check that nothing of main's was undone. `git range-diff $base..$old
   origin/main..HEAD` shows only what you meant to change, and
   `git diff --stat origin/main HEAD` lists only your files.
3. Run step 1's checks again, then push with the lease that names the head you saw:
   `git push --force-with-lease=<branch>:$old`.
4. If a conflict needs a choice, ask.

## Last

Say the link, what changed in three lines, what you couldn't check, and what the
maintainer has to choose. When it is merged, `make tidy HERE=1` says whether the
worktree can go.

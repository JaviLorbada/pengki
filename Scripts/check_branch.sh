#!/usr/bin/env bash
#
# Reads this branch's commits as a pull request, for what no build or test
# sees: how it is written, how big it is, and what its description needs. It
# changes nothing. A FAIL has to be fixed; a "note" is for you to act on or to
# answer in the description. Exits 1 when anything failed. CI's Lint job runs it
# on every pull request, so what it looks for, and prints, is public.
#
# Usage: Scripts/check_branch.sh [base]
#   base  what the pull request merges into: origin/main, or the branch below
#         it in a stack

set -euo pipefail

cd "$(git rev-parse --show-toplevel)"
base="$(git merge-base "${1:-origin/main}" HEAD)"
failed=0
tools='claude( code)?|codex|chatgpt|copilot(-swe-agent)?|cursor( agent)?|gemini( cli)?|grok'
secrets='BEGIN ([A-Z]+ )*(PRIVATE KEY|CERTIFICATE)|(gh[oprsu]|github_pat)_[A-Za-z0-9]{20}'
secrets+='|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9]|sk-(ant|proj)-[A-Za-z0-9]'

# say <pass|FAIL|note> <what> [lines]: the first ten lines go under it.
say() {
  printf '%-5s %s\n' "$1" "$2"
  [[ -z "${3:-}" ]] || head -n 10 <<< "$3" | sed 's/^/        /'
  [[ "$1" != FAIL ]] || failed=1
}

# fails <what> <lines>: passes when there are none.
fails() { if [[ -n "$2" ]]; then say FAIL "$1" "$2"; else say pass "$1"; fi; }

# The files changed under some paths, less those deleted.
changed() { git diff --name-only --diff-filter=d "$base" HEAD -- "$@"; }
added() { git diff --name-only --diff-filter=A "$base" HEAD -- "$@"; }
# Every line the commits add, in files and in messages, each after its commit
# and where it is: main gets the commits, so a later one can't take a line back.
written() {
  git log -p -U0 --no-ext-diff --no-color --format='commit %h' "$base..HEAD" | awk '
    /^commit / { commit = $2; next }
    /^diff --git / { header = 1; next }
    /^@@ / { header = 0; next }
    header && /^\+\+\+ / { file = substr($0, 7) }
    !header && /^\+/ { print commit " " file ": " substr($0, 2) }'
  local commit
  for commit in $(git rev-list --abbrev-commit "$base..HEAD"); do
    git log -1 --format=%B "$commit" | sed "s/^/$commit its message: /"
  done
}
# Whatever is under .claude, in any letter case, but a link to a skill.
private_agent_files() {
  local commit mode blob path
  for commit in $(git rev-list --abbrev-commit "$base..HEAD"); do
    git ls-tree -r "$commit" | { grep -iE $'\t"?\.claude(/|$)' || true; } | while read -r mode _ blob path; do
      [[ "$mode" == 120000 && "$path" =~ ^\.claude/skills/[A-Za-z0-9_-]+$ &&
        "$(git cat-file blob "$blob")" == "../../.agents/skills/${path##*/}" ]] || echo "$commit $path"
    done
  done
}
diagram() { git show "HEAD:$1" | awk '/^```mermaid/ { on = 1 } on { print } on && /^```$/ { exit }'; }

[[ -n "$(git rev-list "$base..HEAD")" ]] || { echo "check_branch.sh: no commits since $base" >&2; exit 1; }
written="$(written)"

[[ -z "$(git status --porcelain)" ]] || say note "not committed, so not read here" "$(git status --porcelain)"

fails "commits: no co-author or \"Generated with\" lines" \
  "$(git log --format='%h %B' "$base..HEAD" | grep -Ei '^([0-9a-f]+ )?(co-author(ed)?-by|.{0,8}generated (with|by|using))' || true)"
fails "commits: no merges, main comes in by a rebase" "$(git log --merges --format='%h %s' "$base..HEAD")"
fails "commits: no coding tool as author or committer" \
  "$(git log --format=$'%h %an <%ae>\n%h %cn <%ce>' "$base..HEAD" |
    grep -Ei "^[0-9a-f]+ ($tools)(\[bot\])? <|@(anthropic|openai)\.com>$" | sort -u || true)"
# The names the tests and the docs use for nobody's home.
fails "text: no path of someone's home or temp folder" \
  "$(sed -E 's#/Users/(someone|someoneelse|me|you)([^A-Za-z0-9_-]|$)#\2#g' <<< "$written" |
    grep -E '/Users/[A-Za-z0-9_]|/private/(tmp|var/folders)/|/var/folders/[a-z0-9_]{2}/' || true)"
# Only where it is: the log of a check is public too.
fails "text: no key, token or certificate" \
  "$(grep -E "$secrets" <<< "$written" | cut -d: -f1 | sort -u || true)"
fails "files: nothing in .claude but links to .agents/skills" "$(private_agent_files)"

release="$(changed version.env)"
[[ -n "$release" ]] || fails "changes: the line goes in a file of its own, not in CHANGELOG.md" "$(changed CHANGELOG.md)"
fails "changes: each file is a list, \"- \" first" \
  "$(for file in $(changed changes); do [[ "$(git show "HEAD:$file" | head -c 2)" == "- " ]] || echo "$file"; done)"
fails "diagrams: the README's is docs/architecture.md's first" \
  "$(diff <(diagram README.md) <(diagram docs/architecture.md) || true)"
fails "models: a new one is in AGENTS.md and docs/architecture.md" \
  "$(for file in $(added Sources/PengkiApp/Models Sources/PengkiApp/ViewModels | grep 'Model\.swift$' || true); do
    name="$(basename "$file" .swift)"
    for doc in AGENTS.md docs/architecture.md; do git grep -qw "$name" HEAD -- "$doc" || echo "$name isn't in $doc"; done
  done)"

lines="$(git diff --numstat "$base" HEAD | awk '{ n += $1 + $2 } END { print n + 0 }')"
[[ "$lines" -le 300 ]] || say note "$lines lines changed: split it, or say why it stays whole"
bodies="$(for commit in $(git rev-list --reverse "$base..HEAD"); do
  [[ -z "$(git log -1 --format=%b "$commit")" ]] || git log -1 --format='%h %s' "$commit"
done)"
[[ -z "$bodies" ]] || say note "commits with a body: only where the diff can't show why" "$bodies"
[[ -z "$(changed Sources)" || -n "$(changed changes)$release" ]] ||
  say note "no file in changes: say in the description that no user would notice"
[[ -z "$(changed Sources/PengkiApp/Views)" ]] || say note "views changed: the description needs Before and After" "$(changed Sources/PengkiApp/Views)"
deletes="$(changed Sources/PengkiKit/{Clean,Safety,Scanners} Sources/PengkiApp/Models/CleaningModel.swift)"
[[ -z "$deletes" ]] || say note "this can change what gets deleted: ask Codex too, while it is a draft" "$deletes"
conflicts="$(git merge-tree --write-tree --name-only --no-messages "${1:-origin/main}" HEAD | tail -n +2)" ||
  say note "conflicts with ${1:-origin/main}: rebase" "$conflicts"

exit "$failed"

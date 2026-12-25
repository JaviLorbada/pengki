#!/usr/bin/env bash
#
# Removes this repository's git worktrees that are done with: nothing in them
# is unsaved, and their work is on GitHub's main. Without --remove it only
# says which could go, their sizes, and why the others stay. Whatever it isn't
# sure of stays, and so does a worktree a command fails on; it still exits 0.
#
# Usage: Scripts/tidy.sh [--here] [--remove]
#   --here    only the worktree it runs in, as when its session is over
#   --remove  removes the ones that can go, and their local branches
#   GH=path   the gh to ask about merged pull requests
#
# It tidies the repository of the folder it runs in, so a checkout without it
# can run main's: git show origin/main:Scripts/tidy.sh | bash -s -- --here

set -euo pipefail

# This script, and the shells and make right above it, which are in its folder
# only to run it. An agent or an editor above them works there, so it counts.
own_processes() {
  local pid=$$ line
  while line="$(ps -o ppid=,comm= -p "$pid")"; do
    [[ "$pid" == "$$" || "$line" =~ [\ /-](ba|z|fi|da)?sh$ || "$line" =~ [\ /](gnu|g)?make$ ]] || break
    echo "$pid"
    read -r pid _ <<< "$line"
  done
}

# Whether main has every commit up to one: by content, as a rebase gives them
# new ids, or because its pull request was merged at exactly that commit.
is_on_main() {
  local merges missing merged
  merges="$(git rev-list --merges "$main..$1")" || return 1
  missing="$(git cherry "$main" "$1")" || return 1
  # git cherry leaves out merge commits, which can hold work of their own.
  [[ -n "$merges" || "$missing" == *+* ]] || return 0
  merged="$("${GH:-gh}" api "repos/{owner}/{repo}/commits/$1/pulls" --jq \
    ".[] | select(.merged_at and .base.ref == \"main\" and .head.sha == \"$1\") | .number" 2>/dev/null)" || return 1
  [[ -n "$merged" ]]
}

# Why the worktree at a path, at a commit, has to stay, or "can go", said only
# at the end, once nothing has failed.
verdict() {
  local path="$1" real other left used processes user
  real="$(realpath "$path" 2>/dev/null)" || { echo "its folder is gone"; return; }
  for other in "${paths[@]}"; do
    [[ "$other" != "$path"/* ]] || { echo "another worktree is inside it"; return; }
  done
  # Less the ignored files that are made again, by the rule of docs/safety.md
  # and GitStatus.swift.
  left="$(git -C "$path" status --porcelain -z --untracked-files=normal --ignored=matching 2>/dev/null | tr '\0' '\n' |
    sed -E '/^!! (.*\/)?(\.DS_Store$|(\.build|build|target|dist|node_modules|Pods|\.venv|\.astro|\.swiftpm)\/)/d')" ||
    { echo "git can't read it"; return; }
  case "$left" in
    '') ;;
    '!! '*) echo "git ignores ${left:3}, which may matter" | head -n 1; return ;;
    *) echo "it has changed or untracked files"; return ;;
  esac
  is_on_main "$2" || { echo "it has commits that aren't on main"; return; }
  # A session that only waits has no process. HEAD's log says when it last
  # moved, or the worktree was made: by its entry, as git's upkeep rewrites
  # the file. With --here the session says it is over.
  used="$(git -C "$path" reflog -1 --date=unix --format=%gd HEAD 2>/dev/null | tr -dc 0-9)" || used=''
  [[ -n "$here" || $(($(date +%s) - ${used:-$(date +%s)})) -ge 86400 ]] || { echo "used in the last day"; return; }
  # lsof escapes other characters, so such a path wouldn't be found.
  [[ "$real" != *[!a-zA-Z0-9\ /._@%+=:,~-]* ]] || { echo "its path can't be looked up in lsof"; return; }
  # Each process's number, name, folder and programs, a line each.
  processes="$(lsof -a -u "$UID" -d cwd,txt -Fpcn 2>/dev/null)" || { echo "lsof failed"; return; }
  user="$(FOLDER="$real/" OWN=" $own " awk '
    /^p/ { pid = substr($0, 2) }
    /^c/ { name = substr($0, 2) }
    /^n/ && index(tolower(substr($0, 2) "/"), tolower(ENVIRON["FOLDER"])) == 1 &&
      !index(ENVIRON["OWN"], " " pid " ") { found = name " (" pid ")" }
    END { print found }' <<< "$processes")" || { echo "awk failed"; return; }
  [[ -z "$user" ]] || { echo "$user is running in it"; return; }
  echo "can go"
}

# Removes the worktree at a path, unless it has a commit since the one checked,
# and then its branch.
remove() {
  [[ "$(git -C "$1" rev-parse HEAD)" == "$2" ]] && git worktree remove "$1" || return 1
  if [[ -n "$3" && "$3" != main && "$(git rev-parse "refs/heads/$3")" == "$2" ]]; then
    git branch -q -D "$3" || true
  fi
}

# All in a function, so bash has read this file to its end before a worktree
# goes, which may be the one it is in.
tidy() {
  local here='' remove='' option top line i=-1 size answer unfetched=''
  for option in "$@"; do
    case "$option" in
      --here) here=yes ;;
      --remove) remove=yes ;;
      *) echo "usage: tidy.sh [--here] [--remove]" >&2; exit 2 ;;
    esac
  done
  # A git hook's variables would name another checkout than the folder does.
  # shellcheck disable=SC2046 # One name per word.
  unset $(git rev-parse --local-env-vars)
  export GIT_TERMINAL_PROMPT=0 GIT_OPTIONAL_LOCKS=0 LC_ALL=C
  main=refs/remotes/origin/main
  own="$(own_processes | tr '\n' ' ')"
  top="$(git rev-parse --show-toplevel)"

  paths=() commits=() branches=() locks=()
  while IFS= read -r -d '' line; do
    case "$line" in
      'worktree '*) i=$((i + 1)); paths[i]="${line#worktree }" commits[i]='' branches[i]='' locks[i]='' ;;
      'HEAD '*) commits[i]="${line#HEAD }" ;;
      'branch '*) branches[i]="${line#branch refs/heads/}" ;;
      locked*) locks[i]=yes ;;
    esac
  done < <(git worktree list --porcelain -z)
  [[ "$i" -ge 0 ]] || { echo "tidy.sh: git lists no worktrees" >&2; exit 1; }
  # The main checkout, always the first: from there, the folder this runs in
  # can go.
  cd "${paths[0]}"
  git fetch --quiet --no-auto-maintenance origin "+refs/heads/main:$main" || unfetched=yes

  [[ -z "$here" || ! "$top" -ef "${paths[0]}" ]] || echo "stays: this is the main checkout"
  for ((i = 1; i < ${#paths[@]}; i++)); do
    [[ -z "$here" || "$top" -ef "${paths[i]}" ]] || continue
    size="$(du -sh "${paths[i]}" 2>/dev/null | cut -f1)" || true
    if [[ -n "$unfetched" ]]; then
      answer="main couldn't be fetched"
    elif [[ -n "${locks[i]}" ]]; then
      answer="git has locked it"
    else
      answer="$(verdict "${paths[i]}" "${commits[i]}")" || true
    fi
    if [[ "$answer" == "can go" && -n "$remove" ]]; then
      remove "${paths[i]}" "${commits[i]}" "${branches[i]}" && answer=removed || answer="git didn't remove it"
    fi
    [[ "$answer" == "can go" || "$answer" == removed ]] || answer="stays: ${answer:-something failed}"
    echo "${size:-?}  ${paths[i]}  $answer"
  done
}

tidy "$@"; exit

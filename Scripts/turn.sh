#!/usr/bin/env bash
#
# Runs a heavy command once this Mac has room for it. Sessions work in many
# worktrees at once, and a build, a test run or a benchmark in each slows all
# of them until tests time out and are run again. So they take turns: two
# commands at a time, whichever checkout or clone they come from, and the
# next starts when one ends. make's build, test, check, acceptance, analyze,
# app and benchmark run through it.
#
# Usage: Scripts/turn.sh <command> [argument...]
#   PENGKI_TURNS=n  how many run at once; 2 if not given, 0 for no waiting
#
# It exits as the command does. A command that takes a turn inside another's
# shares it, so it can't wait for itself.

set -euo pipefail

[[ $# -gt 0 ]] || { echo "usage: turn.sh <command> [argument...]" >&2; exit 2; }
turns="${PENGKI_TURNS:-2}"
[[ "$turns" =~ ^[0-9]+$ ]] || { echo "turn.sh: PENGKI_TURNS is $turns, not a number" >&2; exit 2; }
if [[ -n "${PENGKI_HAS_TURN:-}" || "$turns" -eq 0 ]]; then
  exec "$@"
fi

# One folder for every checkout, and only this user's. A file per turn: whoever
# holds its lock has the turn, and writes in it what for. The lock goes with
# the process, however it ends, so no turn is left taken.
folder="/tmp/pengki-turns-$UID"
mkdir -m 700 "$folder" 2>/dev/null || true
[[ -O "$folder" && ! -L "$folder" ]] || { echo "turn.sh: $folder is someone else's" >&2; exit 1; }

waiting=
while :; do
  for ((turn = 1; turn <= turns; turn++)); do
    # Opened without emptying it: it may say what another command is doing.
    exec 9<> "$folder/$turn"
    if lockf -s -t 0 9; then
      break 2
    fi
  done
  if [[ -z "$waiting" ]]; then
    waiting=yes
    echo "turn.sh: waiting for one of $turns turns, taken by:" >&2
    for ((turn = 1; turn <= turns; turn++)); do
      sed 's/^/  /' "$folder/$turn" >&2
    done
  fi
  sleep 1
done
echo "$* (in $PWD, since $(date +%H:%M))" > "$folder/$turn"
[[ -z "$waiting" ]] || echo "turn.sh: starting" >&2

# The command doesn't get the lock, or a service it leaves running, as
# SwiftPM's build service can be, would keep the turn.
PENGKI_HAS_TURN=yes "$@" 9>&-

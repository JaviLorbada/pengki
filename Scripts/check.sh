#!/usr/bin/env bash
#
# Everything a pull request needs, side by side: builds once, then lints, runs
# the tests and, given the dotfiles checkout, the acceptance suite, all at the
# same time. It prints a line per check, and what a failed one printed.
#
# Usage: Scripts/check.sh [path to dotfiles checkout]
#        DOTFILES=... Scripts/check.sh
#   LOGS=folder  keeps every check's whole output there

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
dotfiles="${1:-${DOTFILES:-}}"

if [[ -n "${LOGS:-}" ]]; then
  mkdir -p "$LOGS"
  logs="$(cd "$LOGS" && pwd)"
else
  logs="$(mktemp -d)"
  trap 'rm -rf "$logs"' EXIT
fi

# check <name> <command...>: runs it into its log, then says how it went.
check() {
  local name="$1" started=$SECONDS
  shift
  if "$@" > "$logs/$name.log" 2>&1; then
    echo "pass  $name ($((SECONDS - started)) s)"
  else
    # In one write, so two failures don't mix their lines. The tests that
    # failed first: hundreds that passed may have ended after them.
    printf '%s\n' "FAIL  $name ($((SECONDS - started)) s), its last lines:
$({ grep -a 'recorded an issue' "$logs/$name.log" | head -n 20 || true
    tail -n 40 "$logs/$name.log"; } | sed 's/^/      /')"
    return 1
  fi
}

# Built first and once, and handed over: SwiftPM lets one command at a time
# use .build, so a check that built for itself would wait for the tests.
check build swift build --build-tests || exit 1
binary="$(swift build --show-bin-path)/pengki"
grep 'warning:' "$logs/build.log" | sort -u || true

pids=()
check lint ./Scripts/lint.sh lint & pids+=("$!")
check test swift test --skip-build --parallel & pids+=("$!")
if [[ -n "$dotfiles" ]]; then
  check bats env BINARY="$binary" ./Scripts/bats.sh "$dotfiles" & pids+=("$!")
  check compare env BINARY="$binary" RUN=1 ./Scripts/compare.sh "$dotfiles" & pids+=("$!")
else
  echo "skip  bats and compare: give the dotfiles checkout in DOTFILES"
fi

status=0
for pid in "${pids[@]}"; do wait "$pid" || status=1; done
exit "$status"

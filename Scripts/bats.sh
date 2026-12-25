#!/usr/bin/env bash
#
# Runs the bash script's own acceptance suite, test/devclean.bats from the
# dotfiles repo, unchanged, against the Swift pengki binary, run under the
# script's name, devclean, as which it prints exactly what the script did.
#
# The suite runs "${DOTFILES_DIR}/bin/devclean", where DOTFILES_DIR is the
# parent of the folder holding test_helper.bash. So this builds the binary,
# lays out a throwaway folder with bin/devclean pointing at it next to
# byte-identical copies of the two test files, and runs bats there.
#
# Every test makes its own temp home, so the suite is dealt out to several
# bats at once, and their results are printed as one run: 1..57, in TAP. With
# extra bats arguments, one bats runs them all in order.
#
# Usage: Scripts/bats.sh [path to dotfiles checkout] [extra bats arguments]
#        DOTFILES=... Scripts/bats.sh
#   BINARY=path  a pengki already built, instead of building it
#   JOBS=n   how many bats at once; the Mac's cores, 8 at most, if not given

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
dotfiles="${1:-${DOTFILES:-}}"
[[ -n "$dotfiles" ]] || { echo "bats.sh: give the dotfiles checkout as an argument or in DOTFILES" >&2; exit 2; }
shift || true

for file in test/devclean.bats test/test_helper.bash; do
  [[ -f "$dotfiles/$file" ]] || { echo "bats.sh: $dotfiles/$file not found" >&2; exit 1; }
done
command -v bats >/dev/null || { echo "bats.sh: bats is not installed (brew install bats-core)" >&2; exit 1; }

binary="${BINARY:-}"
if [[ -z "$binary" ]]; then
  swift build --package-path "$root" --product pengki >&2
  binary="$(swift build --package-path "$root" --product pengki --show-bin-path)/pengki"
fi
[[ -x "$binary" ]] || { echo "bats.sh: $binary not found" >&2; exit 1; }

harness="$(mktemp -d)"
trap 'rm -rf "$harness"' EXIT
mkdir -p "$harness/bin" "$harness/test"
ln -s "$binary" "$harness/bin/devclean"
cp "$dotfiles/test/devclean.bats" "$dotfiles/test/test_helper.bash" "$harness/test/"
cmp "$dotfiles/test/devclean.bats" "$harness/test/devclean.bats"
cmp "$dotfiles/test/test_helper.bash" "$harness/test/test_helper.bash"

suite="$harness/test/devclean.bats"
cores="$(sysctl -n hw.ncpu)"
jobs="${JOBS:-$((cores < 8 ? cores : 8))}"
if [[ $# -gt 0 || "$jobs" -le 1 ]]; then
  bats "$@" "$suite"
  exit
fi

# Each bats takes every n-th test, picked by its whole name.
names="$harness/names"
sed -nE 's/^@test "(.*)" \{$/\1/p' "$suite" | sed 's/[][\.*^$+?(){}|]/\\&/g' > "$names"
pids=()
for ((job = 0; job < jobs; job++)); do
  filter="$(awk -v job="$job" -v jobs="$jobs" 'NR % jobs == job' "$names" | paste -sd '|' -)"
  [[ -n "$filter" ]] || continue
  bats --tap --filter "^($filter)\$" "$suite" > "$harness/$job.tap" 2>&1 &
  pids+=("$!")
done
status=0
for pid in "${pids[@]}"; do wait "$pid" || status=1; done

# One run's worth of TAP, numbered again from 1.
total="$(bats --count "$suite")"
echo "1..$total"
cat "$harness"/*.tap | awk '
  /^1\.\.[0-9]+$/ { next }
  /^(not )?ok [0-9]+ / { n++; sub(/ok [0-9]+/, "ok " n) }
  { print }'
# A test no filter picked, or picked twice, must not pass for a full run.
ran="$(cat "$harness"/*.tap | grep -cE '^(not )?ok [0-9]+ ' || true)"
[[ "$ran" -eq "$total" ]] || { echo "bats.sh: ran $ran of $total tests" >&2; exit 1; }
exit "$status"

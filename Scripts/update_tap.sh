#!/usr/bin/env bash
#
# Points the Homebrew tap's cask at a release: writes its version and the app
# zip's SHA-256, as GitHub has it, into Casks/pengki.rb in a checkout of the
# tap, and shows what changed. It commits and pushes nothing.
#
# Usage: Scripts/update_tap.sh <tap checkout> [version]   default version.env's

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../version.env
source "$root/version.env"
tap="${1:?usage: Scripts/update_tap.sh <tap checkout> [version]}"
version="${2:-$MARKETING_VERSION}"
zip="$PRODUCT_NAME-$version.zip"
cask="$tap/Casks/$CLI_NAME.rb"

fail() { echo "update_tap.sh: $1" >&2; exit 1; }

[[ -f "$cask" ]] || fail "no $cask"
[[ -z "$(git -C "$tap" status --porcelain)" ]] || fail "$tap has changes that aren't committed"

# A draft's files can't be downloaded, so a cask for it would fail.
digest="$(gh release view "v$version" --repo JaviLorbada/pengki --json isDraft,assets \
  --jq "select(.isDraft | not) | .assets[] | select(.name == \"$zip\") | .digest")" ||
  fail "couldn't read the release v$version"
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || fail "v$version isn't published with $zip and its SHA-256"

sed -i '' -E \
  -e "s/^  version \".*\"$/  version \"$version\"/" \
  -e "s/^  sha256 \".*\"$/  sha256 \"${digest#sha256:}\"/" "$cask"
for line in "version \"$version\"" "sha256 \"${digest#sha256:}\""; do
  grep -qxF "  $line" "$cask" || fail "$cask has no line to change to: $line"
done

if git -C "$tap" --no-pager diff --exit-code; then
  echo "The cask is already at $version."
fi

#!/usr/bin/env bash
#
# Gives each file git tracks a date made from its content. A build skips the
# files whose dates it has seen, and a checkout dates them all now, so with
# this a build restored from a cache compiles only what differs. For CI: in a
# folder someone works in, it would lose the files' real dates.
#
# Usage: Scripts/date_by_content.sh

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

# Each entry is "mode hash stage<tab>path". The hash's first seven digits, as
# seconds, land between 2001 and 2010. Links (mode 120000) are left alone.
git ls-files --stage -z | perl -0ne '
  chomp;
  my ($mode, $hash, $path) = /^(\d+) ([0-9a-f]+) \d\t(.*)$/s or die "date_by_content.sh: cannot read $_\n";
  next if $mode eq "120000";
  my $date = 1_000_000_000 + hex(substr($hash, 0, 7));
  utime($date, $date, $path) or die "date_by_content.sh: cannot date $path: $!\n";
'

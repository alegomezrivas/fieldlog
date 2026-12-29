#!/usr/bin/env bash
# Fails when the line coverage of a package is below a minimum.
# Usage: tool/check_coverage.sh <package> [minimum percent]
set -euo pipefail

package="$1"
minimum="${2:-90}"
report="packages/$package/coverage/lcov.info"

read -r hit found < <(awk -F: '/^LH:/ {h += $2} /^LF:/ {f += $2} END {print h + 0, f + 0}' "$report")
percent=$(awk -v h="$hit" -v f="$found" 'BEGIN {printf "%.1f", f ? 100 * h / f : 100}')
echo "$package: $percent% of $found lines covered"

if ! awk -v p="$percent" -v m="$minimum" 'BEGIN {exit !(p >= m)}'; then
  echo "Below the minimum of $minimum%." >&2
  exit 1
fi

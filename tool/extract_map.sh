#!/usr/bin/env bash
# Cuts the demo area (Faro, Portugal) out of the latest Protomaps build.
# Requires the pmtiles CLI: https://docs.protomaps.com/pmtiles/cli
set -euo pipefail

cd "$(dirname "$0")/.."
PMTILES="${PMTILES:-pmtiles}"
BBOX="-8.03,36.95,-7.84,37.11"
OUTPUT="assets/map/faro.pmtiles"
MAX_BYTES=$((25 * 1024 * 1024))

# Builds are named by date and recent ones are kept: use the newest available.
for days in $(seq 0 14); do
  url="https://build.protomaps.com/$(date -u -d "-${days} days" +%Y%m%d).pmtiles"
  if curl -fsI "$url" > /dev/null; then
    source_url="$url"
    break
  fi
done
: "${source_url:?No recent Protomaps build was found}"

echo "Source: $source_url"
rm -f "$OUTPUT"
"$PMTILES" extract "$source_url" "$OUTPUT" --bbox="$BBOX" --maxzoom=15

size=$(stat -c %s "$OUTPUT")
echo "Size: $size bytes"
if [ "$size" -gt "$MAX_BYTES" ]; then
  echo "The map is larger than $MAX_BYTES bytes: reduce the area or the zoom." >&2
  exit 1
fi

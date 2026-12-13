#!/usr/bin/env bash
# Removes old chart packages so only the newest N versions of each chart are
# kept, then regenerates index.yaml.
#
# Usage: ./cleanup-charts.sh [--dry-run] [--keep N]

set -euo pipefail

KEEP=10
DRY_RUN=false
REPO_URL="https://daxgrid.github.io/charts/"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=true; shift ;;
    --keep) KEEP="$2"; shift 2 ;;
    -h|--help) sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown argument: $1" >&2; exit 1 ;;
  esac
done

if ! [[ "$KEEP" =~ ^[1-9][0-9]*$ ]]; then
  echo "--keep must be a positive integer" >&2
  exit 1
fi

cd "$(dirname "$0")"

declare -A versions
for file in *.tgz; do
  if [[ "$file" =~ ^(.+)-([0-9]+\.[0-9]+\.[0-9]+.*)\.tgz$ ]]; then
    versions["${BASH_REMATCH[1]}"]+="${BASH_REMATCH[2]}"$'\n'
  else
    echo "Skipping unrecognized file: $file" >&2
  fi
done

removed=0
for chart in $(printf '%s\n' "${!versions[@]}" | sort); do
  # Oldest first; everything except the last $KEEP entries gets removed.
  while read -r version; do
    [[ -z "$version" ]] && continue
    file="$chart-$version.tgz"
    echo "Removing $file"
    $DRY_RUN || rm -- "$file"
    removed=$((removed + 1))
  done < <(printf '%s' "${versions[$chart]}" | sort -V | head -n -"$KEEP")
done

if $DRY_RUN; then
  echo "Dry run: would remove $removed file(s)."
  exit 0
fi

echo "Removed $removed file(s). Regenerating index.yaml..."
helm repo index . --url "$REPO_URL"

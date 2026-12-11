#!/usr/bin/env bash
# Runs helm lint --strict with the settings we deploy with (eureka sidecar enabled, native sidecar).
#
# Usage: .github/scripts/lint-charts.sh [BASE]
#   With BASE (e.g. origin/gh-pages), lints the charts changed since BASE. When folio-common changed,
#   that's every chart that depends on it. When this script or the skip list changed, every chart.
#   Without BASE, lints every chart.
#
# Charts listed in .github/lint-skip.txt are skipped.
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

skip_file=.github/lint-skip.txt

all_charts() {
  for d in charts/*/; do [ -f "$d/Chart.yaml" ] && basename "$d"; done
}

folio_common_dependents() {
  grep -l 'file://../folio-common' charts/*/Chart.yaml | xargs -n1 dirname | xargs -n1 basename
}

if [ -n "${1:-}" ]; then
  changed_files=$(git diff --name-only "$1"...HEAD)
  if echo "$changed_files" | grep -qxE '\.github/scripts/lint-charts\.sh|\.github/lint-skip\.txt'; then
    charts=$(all_charts)
  else
    charts=$(echo "$changed_files" | grep '^charts/' | cut -d/ -f2 | sort -u || true)
    if echo "$charts" | grep -qx folio-common; then
      charts=$( { echo "$charts"; folio_common_dependents; } | sort -u)
    fi
  fi
else
  charts=$(all_charts)
fi

skipped=$(grep -vE '^\s*(#|$)' "$skip_file" 2>/dev/null | awk '{print $1}' || true)

failed=()
linted=0
for chart in $charts; do
  [ -f "charts/$chart/Chart.yaml" ] || continue   # deleted in this change
  if echo "$skipped" | grep -qx "$chart"; then
    echo "::notice title=helm lint skipped::$chart is listed in $skip_file"
    continue
  fi
  echo "::group::$chart"
  if helm dependency update "charts/$chart" >/dev/null \
    && helm lint --strict "charts/$chart" \
      --set eureka.enabled=true \
      --set sidecarContainers.eureka.native=true; then
    linted=$((linted + 1))
  else
    failed+=("$chart")
  fi
  echo "::endgroup::"
done

echo "Linted $linted chart(s)."
if [ ${#failed[@]} -gt 0 ]; then
  for chart in "${failed[@]}"; do echo "::error title=helm lint failed::$chart"; done
  exit 1
fi

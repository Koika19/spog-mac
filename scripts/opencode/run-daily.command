#!/usr/bin/env bash
# Finder double-click launcher: one press runs the daily loop until free limits end or tasks finish.
# Runs in Terminal with caffeinate; re-running on the same day respects the daily quota ledger.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
exec "$ROOT/scripts/opencode/run-daily.sh" \
  --max-tasks "${SPOG_MAX_TASKS:-50}" \
  --max-minutes "${SPOG_MAX_MINUTES:-720}" \
  "$@"

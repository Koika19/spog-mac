#!/usr/bin/env bash
# Launch the local daily OpenCode runner once; it works until daily free quotas end or tasks finish.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PYTHON_BIN="${SPOG_PYTHON:-python3}"
if [ "$(uname -s)" = "Darwin" ] && command -v caffeinate >/dev/null 2>&1 && [ "${SPOG_NO_CAFFEINATE:-0}" != "1" ]; then
  exec caffeinate -i "$PYTHON_BIN" "$ROOT/scripts/opencode/daily_runner.py" "$@"
fi
exec "$PYTHON_BIN" "$ROOT/scripts/opencode/daily_runner.py" "$@"

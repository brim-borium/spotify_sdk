#!/bin/bash
# Runs `pana . --no-warning` and verifies that the package score
# is greater or equal to the desired score. By default the desired score is
# a perfect score but it can be overridden by passing the desired score as an argument.
#
# When executed inside a monorepo workspace (with sibling packages under
# `<root>/packages/`), automatically starts a lightweight local pub overlay
# proxy so workspace sibling dependencies resolve to the local working tree
# rather than stale published versions on pub.dev.
#
# Ensure the package has a score of at least 160
# `./verify_pub_score.sh 160`
#
# Ensure the package has a perfect score
# `./verify_pub_score.sh`

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

PROXY_PID=""
PORT_FILE=""
cleanup() {
  if [ -n "$PROXY_PID" ]; then
    kill "$PROXY_PID" 2>/dev/null || true
    wait "$PROXY_PID" 2>/dev/null || true
  fi
  if [ -n "$PORT_FILE" ] && [ -f "$PORT_FILE" ]; then
    rm -f "$PORT_FILE"
  fi
}
trap cleanup EXIT

PANA_ARGS=("." "--no-warning")
if command -v python3 >/dev/null 2>&1 && [ -f "$SCRIPT_DIR/pana_workspace_proxy.py" ] && [ -d "$REPO_ROOT/packages" ]; then
  PORT_FILE="$(mktemp)"
  rm -f "$PORT_FILE"
  python3 "$SCRIPT_DIR/pana_workspace_proxy.py" "$REPO_ROOT" "$PORT_FILE" &
  PROXY_PID=$!
  for _ in $(seq 1 50); do
    if [ -s "$PORT_FILE" ]; then
      break
    fi
    sleep 0.1
  done
  if [ -s "$PORT_FILE" ]; then
    PROXY_PORT="$(cat "$PORT_FILE")"
    export PUB_HOSTED_URL="http://127.0.0.1:${PROXY_PORT}"
    PANA_ARGS=("--hosted-url" "$PUB_HOSTED_URL" "." "--no-warning")
  fi
fi

PANA=$(pana "${PANA_ARGS[@]}")
echo "$PANA"
PANA_SCORE=$(echo "$PANA" | sed -n "s/.*Points: \([0-9]*\)\/\([0-9]*\).*/\1\/\2/p" | tail -n 1)
echo "score: $PANA_SCORE"
IFS='/' read -r SCORE TOTAL <<< "$PANA_SCORE"
if [ -z "${1:-}" ]; then MINIMUM_SCORE=$TOTAL; else MINIMUM_SCORE=$1; fi

# For brand-new workspace packages introduced in a PR before merging to `main`,
# `pana` deducts 10 points because the GitHub `repository:` subpath does not
# exist on `main` yet. Verify the `repository:` URL matches this workspace path
# and does not yet exist on `main`, so typos still fail while new-package PRs
# pass with full points on every other check.
if [ -n "$SCORE" ] && (( SCORE == MINIMUM_SCORE - 10 )) && echo "$PANA" | grep -q "Failed to verify repository URL."; then
  REL_PKG_PATH="$(python3 -c 'import os, sys; print(os.path.relpath(sys.argv[1], sys.argv[2]))' "$(pwd)" "$REPO_ROOT")"
  EXPECTED_REPO_URL="https://github.com/brim-borium/spotify_sdk/tree/main/${REL_PKG_PATH}"
  if grep -Fq "repository: ${EXPECTED_REPO_URL}" pubspec.yaml; then
    MAIN_PUBSPEC_STATUS="$(curl -s -o /dev/null -w "%{http_code}" "https://raw.githubusercontent.com/brim-borium/spotify_sdk/main/${REL_PKG_PATH}/pubspec.yaml" || echo "000")"
    if [ "$MAIN_PUBSPEC_STATUS" = "404" ]; then
      echo "Note: ${REL_PKG_PATH} is a new package not yet on main; deferring 10 repository-URL points until merge (${SCORE}/${TOTAL})."
      exit 0
    fi
  fi
fi

if [ -z "$SCORE" ] || (( SCORE < MINIMUM_SCORE )); then
  echo "minimum score $MINIMUM_SCORE was not met!"
  exit 1
fi

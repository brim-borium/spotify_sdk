#!/usr/bin/env bash
# Lists relative paths (packages/<name>) of every publishable package in the
# workspace (skipping directories without pubspec.yaml or with publish_to: none).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

for pkg_dir in "$REPO_ROOT"/packages/*; do
  [ -d "$pkg_dir" ] || continue
  pubspec="$pkg_dir/pubspec.yaml"
  [ -f "$pubspec" ] || continue
  if grep -Eq '^[[:space:]]*publish_to:[[:space:]]*["'\'']?none["'\'']?[[:space:]]*$' "$pubspec"; then
    continue
  fi
  echo "packages/$(basename "$pkg_dir")"
done

#!/usr/bin/env bash
# Validates `pub publish --dry-run` on EVERY publishable workspace package,
# even when the local package version already exists on pub.dev (unlike
# `melos publish --dry-run`, which silently skips already-published versions).

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

PACKAGES=()
for pkg_dir in "$REPO_ROOT"/packages/*; do
  [ -d "$pkg_dir" ] || continue
  pubspec="$pkg_dir/pubspec.yaml"
  [ -f "$pubspec" ] || continue
  if grep -Eq '^[[:space:]]*publish_to:[[:space:]]*["'\'']?none["'\'']?[[:space:]]*$' "$pubspec"; then
    continue
  fi
  PACKAGES+=("packages/$(basename "$pkg_dir")")
done

if [ "${#PACKAGES[@]}" -eq 0 ]; then
  echo "Error: No publishable packages discovered under packages/." >&2
  exit 1
fi

BACKUP_DIR="$(mktemp -d)"
if [ -f "$REPO_ROOT/pubspec.lock" ]; then
  cp "$REPO_ROOT/pubspec.lock" "$BACKUP_DIR/pubspec.lock"
fi
if [ -f "$REPO_ROOT/.dart_tool/package_config.json" ]; then
  cp "$REPO_ROOT/.dart_tool/package_config.json" "$BACKUP_DIR/package_config.json"
fi

PROXY_PID=""
PORT_FILE=""
stop_proxy() {
  if [ -n "$PROXY_PID" ]; then
    kill "$PROXY_PID" 2>/dev/null || true
    wait "$PROXY_PID" 2>/dev/null || true
    PROXY_PID=""
  fi
  if [ -n "$PORT_FILE" ] && [ -f "$PORT_FILE" ]; then
    rm -f "$PORT_FILE"
    PORT_FILE=""
  fi
}

cleanup() {
  stop_proxy
  if [ -f "$BACKUP_DIR/pubspec.lock" ]; then
    cp "$BACKUP_DIR/pubspec.lock" "$REPO_ROOT/pubspec.lock"
  fi
  if [ -f "$BACKUP_DIR/package_config.json" ]; then
    cp "$BACKUP_DIR/package_config.json" "$REPO_ROOT/.dart_tool/package_config.json"
  fi
  rm -rf "$BACKUP_DIR"
}
trap cleanup EXIT

for pkg in "${PACKAGES[@]}"; do
  pkg_name="$(basename "$pkg")"
  echo "=== Dry-run publish validation: $pkg_name ==="

  stop_proxy
  PORT_FILE="$(mktemp)"
  rm -f "$PORT_FILE"
  python3 "$SCRIPT_DIR/pana_workspace_proxy.py" --for-publish "$pkg_name" "$REPO_ROOT" "$PORT_FILE" &
  PROXY_PID=$!

  for _ in $(seq 1 50); do
    if [ -s "$PORT_FILE" ]; then
      break
    fi
    sleep 0.1
  done

  if [ ! -s "$PORT_FILE" ]; then
    echo "Error: Failed to start local pub proxy for $pkg_name" >&2
    exit 1
  fi

  PROXY_PORT="$(cat "$PORT_FILE")"
  if grep -Eq '^[[:space:]]*sdk:[[:space:]]*flutter[[:space:]]*$' "$REPO_ROOT/$pkg/pubspec.yaml"; then
    (cd "$REPO_ROOT/$pkg" && PUB_HOSTED_URL="http://127.0.0.1:${PROXY_PORT}" flutter pub publish --dry-run)
  else
    (cd "$REPO_ROOT/$pkg" && PUB_HOSTED_URL="http://127.0.0.1:${PROXY_PORT}" dart pub publish --dry-run)
  fi
done

echo "All ${#PACKAGES[@]} publishable packages passed publish dry-run validation."

#!/bin/sh
set -eu

REPO_NAME="ios-sdk"
FRAMEWORK_NAME="SpotifyiOS.xcframework"
TARGET_DIR="spotify_sdk_ios/${REPO_NAME}"
XCFRAMEWORK_DIR="${TARGET_DIR}/${FRAMEWORK_NAME}"

if [ "${1:-}" != "--force" ] && \
   [ -f "${XCFRAMEWORK_DIR}/ios-arm64/SpotifyiOS.framework/SpotifyiOS" ] && \
   [ -f "${XCFRAMEWORK_DIR}/ios-arm64_x86_64-simulator/SpotifyiOS.framework/SpotifyiOS" ]; then
  echo "${FRAMEWORK_NAME} already present; skipping clone (pass --force to re-download)."
  exit 0
fi

rm -fR "${TARGET_DIR}"
mkdir -p "${TARGET_DIR}"
git clone https://github.com/spotify/${REPO_NAME} "${TARGET_DIR}"
git -C "${TARGET_DIR}" checkout tags/v5.0.1
find "./${TARGET_DIR}" -mindepth 1 -maxdepth 1 -not -name "${FRAMEWORK_NAME}" -exec rm -rf '{}' \; # Keep only the xcframework folder

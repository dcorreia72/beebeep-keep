#!/usr/bin/env bash
# Build the BeeBEEP Keep history-protected desktop bundle for Linux x86_64
# from this repository checkout.
#
# Requirements on the host:
#   - git, python3 with venv, tar, sha256sum
#   - Docker (falls back to `sg docker` when the current shell lacks docker group access)
#
# Environment overrides:
#   WORK_DIR        build workspace (default: <repo>/.build-keep)
#   QT_MIRROR       Qt online repository mirror (default: https://qt.mirror.constant.com)
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "$REPO_DIR/Version.txt")"
QT_VERSION="6.12.1"
QT_DIR_NAME="gcc_64"
QT_MODULES=(qtconnectivity qtmultimedia qthttpserver qtwebsockets qtimageformats)
QT_MIRROR="${QT_MIRROR:-https://qt.mirror.constant.com}"
WORK_DIR="${WORK_DIR:-$REPO_DIR/.build-keep}"
DIST_DIR="$REPO_DIR/dist-keep"
BUNDLE_NAME="beebeep-keep-${VERSION}-linux-x86_64"

run_docker() {
  if docker info >/dev/null 2>&1; then
    docker "$@"
  else
    sg docker -c "$(printf '%q ' docker "$@")"
  fi
}

mkdir -p "$WORK_DIR/tmp" "$WORK_DIR/build" "$WORK_DIR/out" "$DIST_DIR"
export TMPDIR="$WORK_DIR/tmp"

# 1. Qt 6.12.1 for linux_gcc_64 (cached in the work directory).
if [ ! -x "$WORK_DIR/qt/$QT_VERSION/$QT_DIR_NAME/bin/qmake" ]; then
  python3 -m venv "$WORK_DIR/venv"
  "$WORK_DIR/venv/bin/pip" install --no-cache-dir -q aqtinstall
  "$WORK_DIR/venv/bin/aqt" install-qt linux desktop "$QT_VERSION" "linux_${QT_DIR_NAME}" \
    -O "$WORK_DIR/qt" -b "$QT_MIRROR" -m "${QT_MODULES[@]}"
fi

# 2. Build in an Ubuntu 24.04 container with the pinned build dependencies.
run_docker build -q -t beebeep-keep-builder -f "$REPO_DIR/scripts/keep/Dockerfile.linux-build" "$REPO_DIR/scripts/keep"
run_docker run --name beebeep-keep-build --rm \
  --user "$(id -u):$(id -g)" -e HOME=/tmp \
  -v "$REPO_DIR":/src:ro \
  -v "$WORK_DIR/qt":/opt/Qt:ro \
  -v "$WORK_DIR/build":/build \
  -v "$WORK_DIR/out":/out \
  -v "$REPO_DIR/scripts/keep/build-inside.sh":/build-inside.sh:ro \
  beebeep-keep-builder bash /build-inside.sh

# 3. Assemble the portable desktop bundle.
STAGE="$WORK_DIR/$BUNDLE_NAME"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -a "$WORK_DIR/out/." "$STAGE/"
rm -rf "$STAGE/beebeep-data"
cp "$REPO_DIR/beebeep.rc" "$STAGE/beebeep.rc"
cp "$REPO_DIR/LICENSE" "$STAGE/LICENSE"
cp "$REPO_DIR/packaging/README-KEEP.txt" "$STAGE/README-KEEP.txt"

rm -rf "$DIST_DIR/$BUNDLE_NAME" "$DIST_DIR/$BUNDLE_NAME.tar.gz" "$DIST_DIR/$BUNDLE_NAME.tar.gz.sha256"
cp -a "$STAGE" "$DIST_DIR/$BUNDLE_NAME"
tar -C "$DIST_DIR" -czf "$DIST_DIR/$BUNDLE_NAME.tar.gz" "$BUNDLE_NAME"
(cd "$DIST_DIR" && sha256sum "$BUNDLE_NAME.tar.gz" > "$BUNDLE_NAME.tar.gz.sha256")

echo "Built $DIST_DIR/$BUNDLE_NAME.tar.gz"
cat "$DIST_DIR/$BUNDLE_NAME.tar.gz.sha256"

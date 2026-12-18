#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIST_DIR="$ROOT_DIR/dist"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT

mkdir -p "$DIST_DIR"

BUILD_ARGS=(
  --onefile
  --clean
  --noconfirm
  --name bs3d_key_tool
  --distpath "$DIST_DIR"
  --workpath "$WORK_DIR/build"
  --specpath "$WORK_DIR"
  --collect-submodules cryptography
  "$ROOT_DIR/bs3d_key_tool.py"
)

if command -v uv >/dev/null 2>&1; then
  uv run --with pyinstaller --with cryptography pyinstaller "${BUILD_ARGS[@]}"
else
  VENV_DIR="$WORK_DIR/venv"
  python3 -m venv "$VENV_DIR"
  "$VENV_DIR/bin/pip" install --upgrade pip pyinstaller cryptography
  "$VENV_DIR/bin/pyinstaller" "${BUILD_ARGS[@]}"
fi

chmod +x "$DIST_DIR/bs3d_key_tool"

echo "=== Verifying standalone binary (without PATH / openssl) ==="
env -i HOME="${HOME:-/tmp}" "$DIST_DIR/bs3d_key_tool" selftest
echo "BUILD_OK: $DIST_DIR/bs3d_key_tool"

#!/bin/sh
# 拉取 cj-tauri 到 vendor/（幂等；vendor 不入库）。
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${ROOT_DIR}/vendor/cj-tauri"
REF="${CJ_TAURI_REF:-8ac3788e3e423423e7d60fdf9b636e0f47620a17}"

if [ "${1:-}" = "--force" ]; then
  rm -rf "$DEST"
fi

if [ -f "$DEST/cjpm.toml" ]; then
  echo "vendor/cj-tauri 已存在（--force 可重取）"
  exit 0
fi

mkdir -p "${ROOT_DIR}/vendor"
git clone --quiet https://atomgit.com/qq8864/cj-tauri.git "$DEST"
(cd "$DEST" && git checkout --quiet "$REF")
rm -rf "$DEST/.git"
echo "vendor/cj-tauri 就绪（ref=${REF}）"

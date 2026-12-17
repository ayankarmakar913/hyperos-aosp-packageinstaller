#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOD_DIR="$ROOT_DIR/module"
DIST_DIR="$ROOT_DIR/dist"
OUT_ZIP="$DIST_DIR/hyperos-aosp-packageinstaller-v1.0.0.zip"

mkdir -p "$DIST_DIR"
rm -f "$OUT_ZIP"

chmod 0755 "$MOD_DIR/META-INF/com/google/android/update-binary" \
           "$MOD_DIR/customize.sh" \
           "$MOD_DIR/service.sh"

(
  cd "$MOD_DIR"
  zip -r9 "$OUT_ZIP" . -x "service.log"
)

echo "Built: $OUT_ZIP"
unzip -l "$OUT_ZIP"

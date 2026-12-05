#!/usr/bin/env bash
# Build a signed Android release APK for Project Skate.
#
# Usage:
#   tools/build_android.sh [output.apk]
#
# Optional environment:
#   BOOT_SCENE=res://scenes/tests/stage4_gameplay_test.tscn
#       Temporarily make that scene the launch scene for this build only.
#   PROJECT_SKATE_ENV_FILE=/path/to/keystore.env
#       Override the local signing config (default:
#       ~/.config/project-skate/keystore.env).
#
# The signing config is intentionally kept outside the repository. See
# docs/ANDROID_BUILD.md for the keystore/update policy.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

ENV_FILE="${PROJECT_SKATE_ENV_FILE:-$HOME/.config/project-skate/keystore.env}"
if [[ -f "$ENV_FILE" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
fi

for name in GODOT_ANDROID_KEYSTORE_RELEASE_PATH \
            GODOT_ANDROID_KEYSTORE_RELEASE_USER \
            GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD; do
  if [[ -z "${!name:-}" ]]; then
    echo "error: $name is not set (see docs/ANDROID_BUILD.md)" >&2
    exit 1
  fi
done

KEYSTORE="$GODOT_ANDROID_KEYSTORE_RELEASE_PATH"
if [[ ! -f "$KEYSTORE" ]]; then
  echo "error: release keystore not found: $KEYSTORE" >&2
  echo "       restore the original keystore; do not generate a new one." >&2
  exit 1
fi

# Refuse to sign with a different key: it would break in-place updates.
if [[ -n "${PROJECT_SKATE_KEYSTORE_SHA256:-}" ]]; then
  actual="$(
    keytool -list -v -keystore "$KEYSTORE" \
      -storepass "$GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD" \
      -alias "$GODOT_ANDROID_KEYSTORE_RELEASE_USER" 2>/dev/null \
    | sed -nE 's/^[[:space:]]*SHA256: (.*)$/\1/p' | head -1
  )"
  if [[ "$actual" != "$PROJECT_SKATE_KEYSTORE_SHA256" ]]; then
    echo "error: keystore fingerprint mismatch." >&2
    echo "       expected: $PROJECT_SKATE_KEYSTORE_SHA256" >&2
    echo "       actual:   $actual" >&2
    echo "       Refusing to build: in-place updates would fail." >&2
    exit 1
  fi
fi

VERSION="$(sed -nE 's/^config\/version="([^"]+)".*/\1/p' project.godot | head -1)"
if [[ -z "$VERSION" ]]; then
  echo "error: could not read config/version from project.godot" >&2
  exit 1
fi

OUT="${1:-build/project-skate-${VERSION}.apk}"
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT" "$OUT.idsig"

BACKUP="$HOME/.cache/project-skate-project.godot.bak"
mkdir -p "$(dirname "$BACKUP")"
cp project.godot "$BACKUP"
restore() {
  cp "$BACKUP" project.godot
  rm -f "$BACKUP"
}
trap restore EXIT

if [[ -n "${BOOT_SCENE:-}" ]]; then
  echo "boot scene override: $BOOT_SCENE"
  python3 - "$BOOT_SCENE" <<'PY'
import re
import sys

path = "project.godot"
scene = sys.argv[1]
text = open(path, encoding="utf-8").read()
text, count = re.subn(
    r'(?m)^run/main_scene="[^"]*"',
    f'run/main_scene="{scene}"',
    text,
    count=1,
)
if count != 1:
    raise SystemExit("could not patch run/main_scene")
open(path, "w", encoding="utf-8").write(text)
PY
fi

echo "building $OUT (version $VERSION)…"
godot --headless --path . --export-release "Android" "$OUT"

echo
echo "APK:    $OUT"
echo "size:   $(du -h "$OUT" | cut -f1)"
sha256sum "$OUT"

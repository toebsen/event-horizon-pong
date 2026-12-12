#!/usr/bin/env bash
# Locates (or downloads) a Godot binary and runs it with the given arguments.
# Order: $GODOT env var → `godot` on PATH → cached download in .tools/.
set -euo pipefail
GODOT_VERSION="${GODOT_VERSION:-4.7.2}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CACHE="$ROOT/.tools/godot-$GODOT_VERSION"

if [[ -n "${GODOT:-}" ]]; then BIN="$GODOT"
elif command -v godot >/dev/null 2>&1; then BIN="$(command -v godot)"
else
  BIN="$CACHE/Godot_v${GODOT_VERSION}-stable_linux.x86_64"
  if [[ ! -x "$BIN" ]]; then
    echo "Downloading Godot $GODOT_VERSION to $CACHE ..." >&2
    mkdir -p "$CACHE"
    URL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"
    curl -fsSL "$URL" -o "$CACHE/godot.zip"
    unzip -q -o "$CACHE/godot.zip" -d "$CACHE"
    chmod +x "$BIN"
  fi
fi
exec "$BIN" "$@"

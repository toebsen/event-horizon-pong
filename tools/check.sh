#!/usr/bin/env bash
# Everything CI runs. Agents: run this before declaring a task done.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .tools
tools/lint.sh
tools/test.sh
# Smoke test: boot the match scene headless for ~2 s and fail on any engine
# error (script parse errors, missing nodes, bad resources, shader errors...).
tools/godot.sh --headless --path . res://src/game/match/match.tscn --quit-after 120 2>&1 | tee .tools/smoke.log
if grep -E "SCRIPT ERROR|Parse Error|ERROR:" .tools/smoke.log; then
  echo "Smoke run reported errors" >&2
  exit 1
fi
echo "All checks passed."

#!/usr/bin/env bash
# Runs the headless unit tests. Usage: tools/test.sh [--filter=substring]
set -euo pipefail
cd "$(dirname "$0")/.."
# Import once so class_name globals and resources are registered.
tools/godot.sh --headless --path . --import >/dev/null 2>&1 || true
tools/godot.sh --headless --path . -s res://tests/run_tests.gd -- "$@"

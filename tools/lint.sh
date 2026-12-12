#!/usr/bin/env bash
# Static checks for GDScript (needs: pip install "gdtoolkit==4.*").
set -euo pipefail
cd "$(dirname "$0")/.."
gdformat --check --line-length 110 src tests
gdlint src tests

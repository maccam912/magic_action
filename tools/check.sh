#!/usr/bin/env bash
# Use GODOT_BIN to select an editor binary outside the shell PATH.
set -euo pipefail
cd "$(dirname "$0")/.."
exec python3 .github/scripts/build.py check

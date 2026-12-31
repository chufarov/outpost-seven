#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
: "${XDG_DATA_HOME:=$HOME/.local/share}"
T="$XDG_DATA_HOME/godot/export_templates/4.8.stable/windows_release_x86_64.exe"
if [ ! -f "$T" ]; then python3 "$ROOT/tools/get_windows_template.py" "$T"; fi
mkdir -p "$ROOT/builds"
godot --headless --editor --path "$ROOT/game" --import
godot --headless --path "$ROOT/game" --export-release 'Windows Desktop' ../builds/OutpostSeven.exe

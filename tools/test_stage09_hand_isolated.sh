#!/usr/bin/env bash
set -euo pipefail
P="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d /tmp/outpost09-qa.XXXXXX)"
trap 'rm -rf "$T"' EXIT
export XDG_DATA_HOME="$T/data" XDG_CONFIG_HOME="$T/config" XDG_CACHE_HOME="$T/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
cp "$P/game/assets/winter_right_view_stage09.glb" "$T/winter_right_view_stage09.glb"
cp "$P/tests/test_stage09_hand_experimental.gd" "$T/test.gd"
printf 'config_version=5\n[application]\nconfig/name="Outpost Stage09 Hand Isolated"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' >"$T/project.godot"
godot --headless --path "$T" --script res://test.gd

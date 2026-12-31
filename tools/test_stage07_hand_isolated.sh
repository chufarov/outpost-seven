#!/usr/bin/env bash
set -euo pipefail
P="$(cd "$(dirname "$0")/.." && pwd)"
A="${1:-$P/art_source/winter_right_view_stage07_refined.glb}"
T="$(mktemp -d /tmp/outpost-stage07-godot.XXXXXX)"
trap 'rm -rf "$T"' EXIT
export XDG_CONFIG_HOME="$T/config" XDG_CACHE_HOME="$T/cache" XDG_DATA_HOME="$T/data"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
cp "$A" "$T/winter_right_view_stage07.glb"
cp "$P/tests/test_stage07_hand_experimental.gd" "$T/test.gd"
cat > "$T/project.godot" <<'EOF'
config_version=5
[application]
config/name="Outpost Stage07 Fitted Hand Isolated"
[rendering]
renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
EOF
if [[ "${STAGE07_EDITOR_IMPORT:-0}" == 1 ]]; then
  timeout 120 "${GODOT:-godot}" --headless --path "$T" --editor --import
  timeout 120 "${GODOT:-godot}" --headless --path "$T" --script res://test.gd
else
  timeout 120 "${GODOT:-godot}" --headless --path "$T" --script res://test.gd -- --direct
fi

#!/usr/bin/env bash
# Requires Blender 4.3+ and Python with numpy, scipy and Pillow.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p art_source/iterations09
blender -b art_source/OutpostSeven_RescueRightHand_Stage07_refined.blend -t 4 -P tools/refine_stage09_winter_hand.py
cp art_source/OutpostSeven_RescueRightHand_Stage09.blend art_source/iterations09/Stage09_iteration3.blend
blender -b art_source/iterations09/Stage09_iteration3.blend -t 4 -P tools/export_stage09_glove_uv.py
python tools/bake_stage09_glove_atlas.py
blender -b art_source/iterations09/Stage09_iteration3_packed.blend -t 4 -P tools/finish_stage09_winter_hand.py
blender -b art_source/OutpostSeven_RescueRightHand_Stage09.blend -t 4 -P tools/test_stage09_hand_deformation.py

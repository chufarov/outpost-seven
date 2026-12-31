# MakeHuman anatomy provenance (CC0 1.0)

Source: https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482

Only explicitly CC0 asset files are included, not MakeHuman application code. The original mesh, morph and material headers attest release under CC0 in September 2020; bundled asset licensing is described in the accompanying `LICENSE.md`, section C. CC0 terms: https://creativecommons.org/publicdomain/zero/1.0/legalcode

| Local source | Upstream path | Verified Git blob SHA |
|---|---|---|
| `base.obj` | `makehuman/data/3dobjs/base.obj` | `d26635e9326e3cca30778fd7b9c00062b03cce09` |
| `caucasian-male-young.target` | `makehuman/data/targets/macrodetails/caucasian-male-young.target` | `c3b82f92c5ced85599199cd184b0faf3b3fc6881` |

Copyright holders and provenance are preserved in both files. The adult male morph is applied before extraction, and the original face/finger topology and UV coordinates are preserved. No unlicensed photograph, scan, or third-party apparel is included.

The official MakeHuman system asset pack explicitly lists `young_caucasian_male` as CC0, author `makehuman_system`: https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html

The diffuse map (`young_lightskinned_male_diffuse.png`, 2048 × 2048 RGB, 3,693,828 bytes, SHA-256 `862a26e335e958b70534cb5f0d7c47ef30ab148a56c42b3e9da969cf76f12963`) and `young_caucasian_male.mhmat` were extracted directly from the official ZIP (verified ZIP local header and CRC32): https://files2.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip

ZIP entry paths: `skins/young_caucasian_male/young_lightskinned_male_diffuse.png` and `skins/young_caucasian_male/young_caucasian_male.mhmat`. The material file explicitly identifies the diffuse filename and CC0 release. The PNG is preserved intact; `art_source/textures/nathan_makehuman_diffuse_2k.jpg` is a same-resolution RGB JPEG copy (quality 94, 4:4:4) for compact runtime export. No claim is made about original scan provenance.

## Reproduction
From project root, run:

```sh
blender -b art_source/OutpostSeven_Nathan_Body.blend -t 2 -P tools/adapt_nathan_makehuman.py
blender -b art_source/OutpostSeven_Nathan_Body.blend -t 2 -P tools/adapt_nathan_gloves.py
```

If Blender export stalls, `python tools/replace_anatomy_glb_diffuse.py` can replace the existing anatomical material diffuse without modifying geometry, UVs or weights. The tool verifies expected image names and writes an atomic GLB replacement.

This produces editable `OutpostSeven_Nathan_Anatomy.blend` and `OutpostSeven_Nathan_InteractionHand.blend`, and exports `game/assets/nathan_body.glb` and `game/assets/hand_right.glb`. The original clothed 16-bone rig, animation names and runtime mesh names are retained; only the head and hands are rebuilt from anatomical topology. Original source mesh is stored intact but the full uncovered body is never exported to the game. Existing apparel is refined with sleeve and leg folds; original procedural cloth texture libraries are retained. The head and exposed hands use the UV-matched CC0 diffuse texture, and eyes are original simple anatomical shells. The standalone mirrored gear gloves are anatomical with padded cuffs/reflective trims. Fingers do not have individual animated bones. This is a genuine anatomical improvement, not a finished photorealistic scanned character or AAA-quality clothing remake.

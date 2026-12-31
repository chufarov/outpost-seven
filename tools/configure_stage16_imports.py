"""Run after Godot initial import to apply Stage16 texture settings without downscaling or changing source maps."""
from pathlib import Path
P=Path(__file__).resolve().parents[1]/'game/assets'
for p in (P/'character15_textures').glob('*.import'):
 if not p.name.startswith(('short02_normal_','cotton_jersey_normal_','polar_fleece_normal_','terlenka_normal_')):continue
 p.write_text(p.read_text().replace('compress/mode=0','compress/mode=2').replace('compress/normal_map=0','compress/normal_map=1').replace('compress/normal_map=2','compress/normal_map=1'))
for p in (P/'character16_textures').glob('*.import'):
 s=p.read_text().replace('mipmaps/generate=false','mipmaps/generate=true').replace('detect_3d/compress_to=1','detect_3d/compress_to=0')
 if 'roughness' in p.name:s=s.replace('compress/mode=0','compress/mode=2')
 p.write_text(s)

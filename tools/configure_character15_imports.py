"""Run after initial Godot import, then reimport; preserve close-ups/skin/alpha detail."""
from pathlib import Path
P=Path(__file__).resolve().parents[1]/'game/assets/character15_textures'
for f in P.glob('*.import'):
 n=f.name;s=f.read_text();s=s.replace('mipmaps/generate=false','mipmaps/generate=true').replace('detect_3d/compress_to=1','detect_3d/compress_to=0')
 if n.startswith(('winter_','home_','hood_','boots_','socks_')):
  s=s.replace('compress/mode=0','compress/mode=2')
  if 'normal' in n:s=s.replace('compress/normal_map=0','compress/normal_map=1').replace('compress/normal_map=2','compress/normal_map=1')
 f.write_text(s)

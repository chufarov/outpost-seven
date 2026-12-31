"""Reproduce the exact original CC0 Poly Haven files in sources.json."""
import json,hashlib,urllib.request
from pathlib import Path
r=Path(__file__).resolve().parents[1]/'art_source/third_party/stage06'
for f in json.loads((r/'sources.json').read_text()):
 p=r/f['path'];p.parent.mkdir(parents=True,exist_ok=True)
 if p.exists() and hashlib.sha256(p.read_bytes()).hexdigest()==f['sha256']:continue
 b=urllib.request.urlopen(urllib.request.Request(f['url'],headers={'User-Agent':'OutpostSeven asset research/1.0'}),timeout=120).read()
 assert hashlib.sha256(b).hexdigest()==f['sha256'],f['path']
 p.write_bytes(b);print(p,len(b))

"""Narrow resource-only pack from verified Stage30, using actual Windows-exported
Godot resources for the 3 revised textures and shared shader. Fresh import can
regenerate unrelated .scn UIDs and duplicate texture entries; do not ship those.
Requires the same Godot version used by the source export and make_pck_update.py.
Actual output is subsequently mounted and fully regression-tested.
"""
from pathlib import Path
import hashlib, json, os, subprocess, sys, tempfile
from make_pck_update import parse
MAGIC_BASE='ec0a9a0e187919c997144b296068611cc5a5db9db22440fddd7c7c58ff4bc936'
TARGETS=('valley_ground_snow_albedo.png-','valley_ground_snow_normal.png-','valley_road_packed_normal.png-')
SHADER='graphics/world_snow_common.gdshaderinc'

def find_targets(names):
 return {p for p in names if p==SHADER or(p.startswith('.godot/imported/') and p.endswith('.ctex') and any(n in p for n in TARGETS))}

def main(stable,fresh,dst):
 stable_bytes,s=parse(stable);fresh_bytes,f=parse(fresh)
 assert hashlib.sha256(stable_bytes).hexdigest()==MAGIC_BASE,'Wrong stable PCK'
 sd={r[0]:r[1:] for r in s};fd={r[0]:r[1:] for r in f};target=find_targets(sd)
 assert len(target)==4 and target==find_targets(fd)
 assert all(sd[p][2]!=fd[p][2] for p in target)
 report={'base_sha256':MAGIC_BASE,'fresh_sha256':hashlib.sha256(fresh_bytes).hexdigest(),'stable_entries':len(sd),'fresh_entries':len(fd),'fresh_extra_entries':sorted(fd.keys()-sd.keys()),'target_replacements':sorted(target)}
 with tempfile.TemporaryDirectory(prefix='stage31-export-resources-',dir=dst.parent)as tmp:
  temp=Path(tmp);files=[]
  # Files in stable PCK are already validated against every stored MD5 by parse.
  for i,name in enumerate(sorted(sd)):
   data,ref=(fresh_bytes,fd[name])if name in target else(stable_bytes,sd[name]);offset,size,md=ref
   p=temp/f'{i:04d}';p.write_bytes(data[offset:offset+size]);files.append({'path':name,'source':str(p)})
  manifest=temp/'manifest.json';manifest.write_text(json.dumps(files,separators=(',',':')))
  script=Path(__file__).with_name('pack_stage31_selected_resources.gd').resolve()
  env=os.environ.copy();env.update(XDG_DATA_HOME=str(temp/'data'),XDG_CONFIG_HOME=str(temp/'config'),XDG_CACHE_HOME=str(temp/'cache'))
  subprocess.run(['godot','--headless','--audio-driver','Dummy','--path',str(Path(__file__).resolve().parents[1]/'game'),'--script',str(script),'--','--manifest='+str(manifest),'--output='+str(dst)],env=env,check=True,timeout=180)
 # This validation is separate from the packer: read every exact resource from disk.
 output,entries=parse(dst);out={r[0]:r[1:] for r in entries};assert out.keys()==sd.keys()
 for name,(offset,size,md) in out.items():
  data,prior=(fresh_bytes,fd[name])if name in target else(stable_bytes,sd[name]);po,ps,pm=prior
  assert size==ps and md==pm and output[offset:offset+size]==data[po:po+ps], name
 report['final_sha256']=hashlib.sha256(output).hexdigest();report['final_size']=len(output);report['final_entries']=len(out);report['reused_byte_identical_entries']=len(out)-len(target);report['replaced_byte_identical_fresh_entries']=len(target)
 (dst.parent/'stage31_exact_resource_manifest.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))

if __name__=='__main__':main(*[Path(s).resolve()for s in sys.argv[1:4]])

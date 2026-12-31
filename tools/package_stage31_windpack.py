"""Create the exact private Windows candidate ZIP from the verified Stage30 ZIP
and the exact regression-tested Stage31 PCK. Reuse the same separate EXE byte for
byte (no embedded PCK), licenses, launch tools, and all other original files.
No native Windows execution is implied. BUILD_MANIFEST validates all ZIP entries.
"""
from pathlib import Path
import hashlib, json, sys, zipfile
BASE_ZIP_SHA='038626ace1a6a3b06c97090e08ca9be572d8080edeb3e2d23541607c33d1fa05'
BASE_PCK_SHA='ec0a9a0e187919c997144b296068611cc5a5db9db22440fddd7c7c58ff4bc936'
BASE_EXE_SHA='582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb'
CANDIDATE_SHA='49588ff33f831e26021c5b474bf66cc5958bcf4566738553c0eee7fbf6c35756'
VERSION='0.31.0-preview.1'
P=Path(__file__).resolve().parents[1]

def sha(data):return hashlib.sha256(data).hexdigest()
def describe(data):return {'bytes':len(data),'sha256':sha(data)}
def main(stable,target,out):
 assert sha(stable.read_bytes())==BASE_ZIP_SHA
 candidate=target.read_bytes();assert sha(candidate)==CANDIDATE_SHA
 assert (P/'VERSION').read_text().strip()==VERSION
 replaced={'OutpostSeven.pck':candidate,'VERSION':(P/'VERSION').read_bytes(),'README_RU.txt':(P/'builds/README_RU.txt').read_bytes()}
 with zipfile.ZipFile(stable) as src,zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED,compresslevel=5)as dst:
  old=json.loads(src.read('BUILD_MANIFEST.json'))
  assert old['version']=='0.30.0-preview.1' and set(old['files'])==set(src.namelist())-{'BUILD_MANIFEST.json'}
  records={}
  for item in src.infolist():
   name=item.filename
   if name=='BUILD_MANIFEST.json':continue
   data=src.read(item);assert describe(data)==old['files'][name],name
   if name=='OutpostSeven.exe':assert sha(data)==BASE_EXE_SHA
   if name=='OutpostSeven.pck':assert sha(data)==BASE_PCK_SHA
   payload=replaced.get(name,data);records[name]=describe(payload);dst.writestr(item,payload,compress_type=zipfile.ZIP_DEFLATED,compresslevel=5)
  manifest={'version':VERSION,'status':'candidate: full Linux Godot source and exact PCK regression; native Windows launch unverified','base_commit':'42a58af16c8e6a13064f16f9d0e7f26b48089876','base_zip_sha256':BASE_ZIP_SHA,'pck_sha256':CANDIDATE_SHA,'exe_sha256':BASE_EXE_SHA,'files':records}
  dst.writestr(src.getinfo('BUILD_MANIFEST.json'),json.dumps(manifest,ensure_ascii=False,indent=2).encode('utf-8'),compress_type=zipfile.ZIP_DEFLATED,compresslevel=5)
 # Verify the actual persisted archive, not just the input payloads.
 with zipfile.ZipFile(out)as dst:
  assert dst.testzip() is None
  actual=json.loads(dst.read('BUILD_MANIFEST.json'));assert actual==manifest
  assert set(dst.namelist())==set(records)|{'BUILD_MANIFEST.json'}
  for name,record in records.items():assert describe(dst.read(name))==record,name
  assert sha(dst.read('OutpostSeven.exe'))==BASE_EXE_SHA and sha(dst.read('OutpostSeven.pck'))==CANDIDATE_SHA
  unchanged=[name for name in records if records[name]==old['files'][name]]
  assert set(records)-set(unchanged)==set(replaced)
 report={'zip_sha256':sha(out.read_bytes()),'zip_bytes':out.stat().st_size,'version':VERSION,'entries':len(records)+1,'unchanged_original_files':len(unchanged),'changed_original_files':sorted(replaced),'build_manifest_rewritten':True,'exact_pck_sha256':CANDIDATE_SHA,'original_windows_exe_sha256':BASE_EXE_SHA,'native_windows_tested':False}
 (out.parent/'Stage31_Windows_Candidate_Manifest.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
if __name__=='__main__':main(*[Path(s).resolve()for s in sys.argv[1:4]])

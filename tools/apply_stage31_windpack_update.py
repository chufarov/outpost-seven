"""Reconstruct the exact regression-tested Stage31 PCK from the verified Stage30
PCK and Stage31_Windpack_PCK_Update.zip, without touching the old file.
"""
from pathlib import Path
import hashlib, json, os, sys, tempfile, zipfile
BASE='ec0a9a0e187919c997144b296068611cc5a5db9db22440fddd7c7c58ff4bc936'
TARGET='49588ff33f831e26021c5b474bf66cc5958bcf4566738553c0eee7fbf6c35756'
SIZE=130354704

def main(stable, patch, output):
 if stable==output or output.exists():raise ValueError('Use a new output path; the stable PCK must not be modified')
 base=stable.read_bytes();assert hashlib.sha256(base).hexdigest()==BASE,'Wrong stable PCK SHA256'
 with zipfile.ZipFile(patch)as z:
  assert set(z.namelist())=={'manifest.json','changed.bin'}
  m=json.loads(z.read('manifest.json'));data=z.read('changed.bin')
 assert m['format']==1 and m['base_sha256']==BASE and m['target_sha256']==TARGET and m['target_size']==SIZE and m['patch_size']==len(data)
 output.parent.mkdir(parents=True,exist_ok=True);target_hash=hashlib.sha256();written=0
 fd,tmp=tempfile.mkstemp(prefix='stage31-windpack-',dir=output.parent)
 try:
  with os.fdopen(fd,'wb')as out:
   for source,offset,count in m['ops']:
    assert source in ['base','patch'] and isinstance(offset,int) and isinstance(count,int) and offset>=0 and count>=0
    blob=base if source=='base' else data;assert offset+count<=len(blob) and written+count<=SIZE
    chunk=memoryview(blob)[offset:offset+count];out.write(chunk);target_hash.update(chunk);written+=count
  assert written==SIZE and target_hash.hexdigest()==TARGET,'Reconstruction mismatch'
  if output.exists():raise FileExistsError(output)
  os.link(tmp,output)
  print('Verified exact Stage31 PCK',written,TARGET)
 finally:
  Path(tmp).unlink(missing_ok=True)
if __name__=='__main__':main(*[Path(s).resolve()for s in sys.argv[1:4]])

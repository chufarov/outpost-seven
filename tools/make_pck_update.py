"""Pack exact PCK update: reused Godot format-4 resource byte ranges + literal ranges.
The resulting manifest reconstructs the exact exported candidate; it is not a custom exporter.
"""
from pathlib import Path
import struct,hashlib,json,sys,zipfile
def sha(data):return hashlib.sha256(data).hexdigest()
def parse(p):
 b=p.read_bytes()
 if b[:4]!=b'GDPC' or struct.unpack_from('<I',b,4)[0]!=4:raise ValueError('Expected Godot pack v4')
 base,d=struct.unpack_from('<QQ',b,24);n=struct.unpack_from('<I',b,d)[0];i=d+4;r=[]
 for _ in range(n):
  l=struct.unpack_from('<I',b,i)[0];i+=4
  name=b[i:i+l].rstrip(b'\0').decode();i+=l
  off,size=struct.unpack_from('<QQ',b,i);md=b[i+16:i+32];flags=struct.unpack_from('<I',b,i+32)[0];i+=36;off+=base
  if hashlib.md5(b[off:off+size]).digest()!=md:raise ValueError('PCK resource checksum '+name)
  r.append((name,off,size,md))
 return b,r
def make(old_path,new_path,out):
 old,x=parse(old_path);new,y=parse(new_path)
 old_by_data={(n,md):o for _,o,n,md in x}
 entries=sorted(y,key=lambda z:z[1]);ops=[];literals=bytearray();last=0
 def add(kind,off,n):
  if not n:return
  if ops and ops[-1][0]==kind and ops[-1][1]+ops[-1][2]==off:ops[-1][2]+=n
  else:ops.append([kind,off,n])
 def literal(start,end):
  n=end-start
  if n>0:add('patch',len(literals),n);literals.extend(new[start:end])
 for _,off,n,md in entries:
  if off<last:raise ValueError('Overlapping resources')
  literal(last,off);prior=old_by_data.get((n,md))
  if prior is not None and old[prior:prior+n]==new[off:off+n]:add('base',prior,n)
  else:literal(off,off+n)
  last=off+n
 literal(last,len(new))
 manifest={'format':1,'base_sha256':sha(old),'target_sha256':sha(new),'target_size':len(new),'patch_size':len(literals),'ops':ops}
 rebuilt=b''.join((old if k=='base' else literals)[o:o+n] for k,o,n in ops)
 assert rebuilt==new;out.mkdir(parents=True,exist_ok=True)
 with zipfile.ZipFile(out/'Stage16_PCK_Update.zip','w',zipfile.ZIP_DEFLATED,compresslevel=5) as z:
  z.writestr('manifest.json',json.dumps(manifest,separators=(',',':')));z.writestr('changed.bin',literals)
 # Verify the on-disk ZIP, not the in-memory builder only.
 with zipfile.ZipFile(out/'Stage16_PCK_Update.zip') as z:
  m=json.loads(z.read('manifest.json'));d=z.read('changed.bin')
  rebuilt=b''.join((old if k=='base' else d)[o:o+n] for k,o,n in m['ops']);assert sha(rebuilt)==m['target_sha256']
 print(json.dumps({k:v for k,v in manifest.items() if k!='ops'},indent=2));print('ops',len(ops),'ZIP bytes',(out/'Stage16_PCK_Update.zip').stat().st_size)
if __name__=='__main__':make(*map(Path,sys.argv[1:4]))

# Read only the required member of the official Godot export template zip using HTTP range requests.
import struct, subprocess, zlib, pathlib, sys, tempfile
url='https://godot-releases.nbg1.your-objectstorage.com/4.8-stable/Godot_v4.8-stable_export_templates.tpz'
def get(start,end=None):
 r=f'{start}-{end}' if end is not None else str(start)
 return subprocess.check_output(['curl','-fsSL','--retry','2','--max-time','180','-r',r,url])
b=get('-65536'); i=b.rfind(b'PK\x05\x06'); _,_,_,_,count,cd_size,cd_offset,_=struct.unpack_from('<4s4H2LH',b,i);cd=b[i-cd_size:i];assert len(cd)==cd_size
at=0
for _ in range(count):
 z=struct.unpack_from('<4s6H3I5H2I',cd,at);assert z[0]==b'PK\x01\x02';method=z[4];crc=z[7];comp=z[8];raw=z[9];nl,el,cl=z[10:13];offset=z[-1];name=cd[at+46:at+46+nl].decode();at+=46+nl+el+cl
 if name.endswith('/windows_release_x86_64.exe'):
  print('MEMBER',name,comp,raw,offset,flush=True);h=get(offset,offset+29);assert h[:4]==b'PK\x03\x04';n,e=struct.unpack_from('<HH',h,26);st=offset+30+n+e;blob=get(st,st+comp-1);assert len(blob)==comp
  data=zlib.decompress(blob,-15) if method==8 else blob;assert len(data)==raw and zlib.crc32(data)&0xffffffff==crc and data[:2]==b'MZ';dest=pathlib.Path(sys.argv[1]);dest.parent.mkdir(parents=True,exist_ok=True);dest.write_bytes(data);print('TEMPLATE_OK',dest,len(data));break
else:raise RuntimeError('member not found')

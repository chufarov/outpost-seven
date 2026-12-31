"""MakeHuman source-coordinate UV rasterization, shared by character texture stages."""
import numpy as np
def obj(p,only_body=False):
 v=[];uv=[];fs=[];grp=""
 for l in p.open():
  a=l.split()
  if not a:continue
  if a[0]=='v':v.append(tuple(map(float,a[1:4])))
  elif a[0]=='vt':uv.append(tuple(map(float,a[1:3])))
  elif a[0]=='g':grp=a[1]
  elif a[0]=='f' and (not only_body or grp=='body'):fs.append([tuple(int(k)-1 for k in q.split('/')[:2]) for q in a[1:]])
 return np.array(v),np.array(uv),fs
def atlas(p,size,only_body=False):
 v,uv,fs=obj(p,only_body);par=list(range(len(v)))
 def find(n):
  while par[n]!=n:par[n]=par[par[n]];n=par[n]
  return n
 for f in fs:
  for i,u in f[1:]:par[find(i)]=find(f[0][0])
 sizes={}
 for i in range(len(v)):r=find(i);sizes[r]=sizes.get(r,0)+1
 rank={r:j for j,r in enumerate(sorted(sizes,key=lambda x:-sizes[x]))}; coords=np.zeros((size,size,3),np.float32); parts=np.full((size,size),-1,np.int8)
 for f in fs:
  for i in range(1,len(f)-1):
   tri=[f[0],f[i],f[i+1]]; pts=np.array([uv[u] for _,u in tri]);pts[:,1]=1-pts[:,1];pts*=size-1
   low=np.maximum(0,np.floor(pts.min(0)).astype(int));high=np.minimum(size-1,np.ceil(pts.max(0)).astype(int));x0,y0=low;x1,y1=high
   if x0>x1 or y0>y1:continue
   a,b,c=pts;den=(b[1]-c[1])*(a[0]-c[0])+(c[0]-b[0])*(a[1]-c[1]);
   if abs(den)<1e-8:continue
   X,Y=np.meshgrid(np.arange(x0,x1+1)+.5,np.arange(y0,y1+1)+.5);w=((b[1]-c[1])*(X-c[0])+(c[0]-b[0])*(Y-c[1]))/den;q=((c[1]-a[1])*(X-c[0])+(a[0]-c[0])*(Y-c[1]))/den;r=1-w-q;ms=(w>=-.002)&(q>=-.002)&(r>=-.002);v0,v1,v2=[v[j] for j,u in tri]; vals=w[...,None]*v0+q[...,None]*v1+r[...,None]*v2;coords[y0:y1+1,x0:x1+1][ms]=vals[ms];parts[y0:y1+1,x0:x1+1][ms]=rank[find(tri[0][0])]
 return coords,parts


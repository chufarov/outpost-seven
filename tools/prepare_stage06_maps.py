"""Generate runtime variants from licensed actual 2K scanned material photos, not noise."""
from pathlib import Path
from PIL import Image
import numpy as np
P=Path(__file__).resolve().parents[1]
r=P/'art_source/third_party/stage06';out=P/'art_source/textures/stage06';out.mkdir(exist_ok=True)
for source,variants in [('terlenka',{'navy':(18,30,43),'slate':(48,57,65),'orange':(159,72,29),'webbing':(36,42,45)}),('fabric_leather_01',{'palm':(30,27,25)}),('cotton_jersey',{'rib':(27,30,31)}),('polar_fleece',{'lining':(72,74,72)})]:
 a=np.asarray(Image.open(r/source/'Diffuse.jpg').convert('RGB').resize((1024,1024),Image.Resampling.LANCZOS)).astype(float);g=a.mean(2);g=g/max(1,np.percentile(g,55));g=np.clip(g,.45,1.55)
 for name,c in variants.items():Image.fromarray(np.uint8(np.clip(g[:,:,None]*np.array(c)[None,None,:],0,255)),'RGB').save(out/(name+'_color.jpg'),quality=92,subsampling=0)
 for k,n in [('nor_gl','normal'),('Rough','rough')]:
  Image.open(r/source/(k+'.jpg')).convert('RGB').resize((1024,1024),Image.Resampling.LANCZOS).save(out/(source+'_'+n+'.jpg'),quality=94,subsampling=0)

import wave, math, numpy as np
from pathlib import Path
p=Path(__file__).resolve().parents[1]/'game/audio';p.mkdir(exist_ok=True)
sr=22050;rng=np.random.default_rng(7)
def write(n,a):
 with wave.open(str(p/(n+'.wav')),'wb') as f:f.setnchannels(1);f.setsampwidth(2);f.setframerate(sr);f.writeframes(np.int16(np.clip(a,-1,1)*32767).tobytes())
def t(d):return np.arange(int(d*sr))/sr
x=t(.74);window=np.where((x<.14)|((x>.30)&(x<.44)),1.,0.);write('alarm',.23*np.sin(2*np.pi*950*x)*window)
x=t(.55);window=np.where((x<.10)|((x>.22)&(x<.32)),1.,0.);write('radio',.18*np.sin(2*np.pi*680*x)*window+.035*rng.normal(size=len(x))*np.exp(-5*x))
x=t(1.7);n=rng.normal(size=len(x));smooth=np.convolve(n,np.ones(25)/25,'same');write('brew',.044*smooth+.09*np.sin(2*np.pi*42*x)*(0.4+0.6*np.sin(x*11)**2)+.012*n)
x=t(.15);write('click',.33*rng.normal(size=len(x))*np.exp(-45*x)+.12*np.sin(2*np.pi*210*x)*np.exp(-40*x))
# Additional original temporary motor, exterior wind and step layers.
x=t(2.0);write('engine',.18*np.sin(2*np.pi*42*x)+.06*np.sin(2*np.pi*84*x)+.025*np.sin(2*np.pi*126*x)+.018*rng.normal(size=len(x)))
x=t(4.0);n=rng.normal(size=len(x));s=np.convolve(n,np.ones(85)/85,'same');write('wind',.13*s+.027*np.sin(2*np.pi*.5*x)*s)
for i in range(4):
 x=t(.24);n=rng.normal(size=len(x));wood=.08*np.convolve(n,np.ones(4+i)/4-i*0,'same') if False else .08*np.convolve(n,np.ones(4+i)/(4+i),'same');write('wood_step_'+str(i),(wood+.06*np.sin(2*np.pi*(82+i*13)*x))*np.exp(-22*x))
 x=t(.28);n=rng.normal(size=len(x));snow=.11*np.convolve(n,np.ones(5+i)/(5+i),'same')+.035*n;write('snow_step_'+str(i),snow*(np.sin(np.pi*x/.28)**1.5))

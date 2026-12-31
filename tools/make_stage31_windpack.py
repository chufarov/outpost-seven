"""Original periodic windpack PBR study (512 RGB; no photos/third-party assets).
Run with Python, NumPy and Pillow. Existing route-distance map stays immutable.
All scale parameters are in texels, with an equally weighted periodic x/y filter.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

SIZE = 512
rng = np.random.default_rng(2026122631)
fy, fx = np.meshgrid(np.fft.fftfreq(SIZE), np.fft.fftfreq(SIZE), indexing="ij")

def unit(a):
    return (a-a.mean())/max(a.std(), 1.e-12)

def field(radius):
    # Periodic isotropic Gaussian convolution; no edge joins or stretched streaks.
    noise = rng.normal(size=(SIZE,SIZE))
    kernel = np.exp(-2*np.pi**2*radius**2*(fx**2+fy**2))
    return unit(np.fft.ifft2(np.fft.fft2(noise)*kernel).real)

def cells(count, rounding):
    # Periodic irregular grain aggregates, with no preferred global direction.
    # Rounded crests are separated by tiny valleys; smooth noise breaks up cells.
    seeds = rng.uniform(0, SIZE, size=(count,2))
    y,x = np.mgrid[:SIZE,:SIZE]
    query = np.stack([x,y],axis=-1).reshape(-1,2)
    distance,_ = cKDTree(seeds, boxsize=SIZE).query(query,k=2)
    gap=distance[:,1]-distance[:,0]
    return unit((1.-np.exp(-gap/rounding)).reshape(SIZE,SIZE))

def rgb(dest, a):
    Image.fromarray(np.rint(np.clip(a,0,255)).astype(np.uint8)).save(dest, optimize=True)

def normal(dest, height, strength):
    dx = (np.roll(height,-1,1)-np.roll(height,1,1))*.5
    dy = (np.roll(height,-1,0)-np.roll(height,1,0))*.5
    s = strength / np.sqrt((dx.var()+dy.var())*.5)
    n = np.stack([-s*dx,-s*dy,np.ones_like(dx)],axis=-1)
    n /= np.linalg.norm(n,axis=-1,keepdims=True)
    rgb(dest,(n*.5+.5)*255)

def build(dest):
    dest.mkdir(parents=True,exist_ok=True)
    grains = field(1.25)
    clusters = field(3.2)
    patches = field(9.0)
    clods = field(20.0)
    cover = field(34.0)
    tiny = field(.55)
    flakes = cells(10500,1.4)
    agglomerates = cells(2400,2.4)
    # Slightly faceted, wind-packed grains with low spatial-frequency variation.
    facets = np.tanh(grains*1.1)
    height = .31*facets + .27*clusters + .19*patches + .15*clods + .12*tiny + .26*flakes + .28*agglomerates
    tone = np.clip(unit(.34*grains+.35*clusters+.38*patches+.42*clods+.17*cover+.10*tiny+.22*flakes+.24*agglomerates),-2.7,2.7)
    # Match the existing cool-neutral snow chromaticity and mean brightness.
    palette=np.array([212.5,224.5,235.5])
    rgb(dest/'valley_ground_snow_albedo.png', palette[None,None,:]+tone[:,:,None]*5.7)
    normal(dest/'valley_ground_snow_normal.png',height,.147)
    # Old snow is less rough: compacted clusters, rounded grains and fine indentations.
    packed = .43*np.tanh(field(2.4)) + .34*field(5.2) + .13*field(1.05) + .30*field(12.) + .23*field(23.) + .21*cells(3800,1.9)
    normal(dest/'valley_road_packed_normal.png', packed, .085)

if __name__ == '__main__':
    import sys
    build(Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/'game/assets')

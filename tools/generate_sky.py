"""Original pastel morning equirectangular sky, periodic seeded cloud noise."""
from pathlib import Path
import numpy as np
from PIL import Image
W,H=1024,512
rng=np.random.default_rng(419)
lat=np.linspace(np.pi/2,-np.pi/2,H,dtype=np.float32)[:,None]
horizon=np.array([237,211,186],dtype=np.float32)
zenith=np.array([92,172,218],dtype=np.float32)
earth=np.array([129,160,144],dtype=np.float32)
t=np.clip(np.sin(lat),0,1)**0.42
base=horizon+(zenith-horizon)*t[:,:,None]
ground=np.clip(-np.sin(lat),0,1)**0.45
base=base*(1-ground[:,:,None])+earth*ground[:,:,None]
base=np.repeat(base,W,axis=1)
noise=np.zeros((H,W),np.float32)
for sw,sh,weight in [(13,7,.5),(28,13,.25),(57,28,.15),(113,57,.10)]:
    a=rng.random((sh,sw),dtype=np.float32)
    a=np.concatenate([a,a[:,:1]],axis=1)
    im=Image.fromarray(a).resize((W+W//sw,H),Image.Resampling.BICUBIC)
    noise+=np.asarray(im)[:,:W]*weight
# Sparse, soft clouds in bands above horizon; fade zenith and ground.
band=np.exp(-((lat-.41)/.40)**2)*np.clip(np.sin(lat)*4,0,1)
n=np.clip((noise-.50)/.17,0,1)
cloud=(n*n*(3-2*n))*band*.83
cloud_color=np.array([254,245,231],dtype=np.float32)
base=base*(1-cloud[:,:,None])+cloud_color*cloud[:,:,None]
Image.fromarray(np.clip(base,0,255).astype(np.uint8),'RGB').save(Path(__file__).resolve().parents[1]/'assets/environment/morning_sky.png',optimize=True)

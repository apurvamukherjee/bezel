"""Finished stills at key times: look.py KEYS out.png W shot:j ..."""
import sys, numpy as np, cv2, math
from PIL import Image
import comp, renderkeys, shots
K=renderkeys.Keys(sys.argv[1]); W=int(sys.argv[3]); H=W*9//16
class One(renderkeys.Keys):
    def around(self,t,look):
        a=self.light(self.i,self.j,look); return a,a,0.0
K.__class__=One
names=[s.name for s in shots.SHOTS]; ims=[]
for a in sys.argv[4:]:
    n,j=a.split(':'); K.i=names.index(n); K.j=[k for k,p in enumerate(K.files[K.i]) if p.endswith(f'_{int(j):03d}.exr')][0]; t=K.times[K.i][K.j]
    ims.append(comp.assemble(min(t,shots.SHOTS[K.i].b-1e-3),W,H,keys=K,sub=4))
c=1 if len(ims)==1 else 2
while len(ims)%c: ims.append(np.zeros_like(ims[0]))
Image.fromarray(np.vstack([np.hstack(ims[i:i+c]) for i in range(0,len(ims),c)])).save(sys.argv[2])

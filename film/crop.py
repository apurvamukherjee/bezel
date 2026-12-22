import sys, comp, renderkeys, numpy as np, time
from PIL import Image
K=renderkeys.Keys(sys.argv[1]); x,y,w,h=map(int,sys.argv[3].split(',')); o=[]
for f in map(int,sys.argv[4:]):
    t=time.time(); im=comp.assemble((f+.5)/30,1920,1080,keys=K,frame_no=f); o.append(im[y:y+h,x:x+w]); print(f,round(time.time()-t,2),comp.subframes((f+.5)/30,1920))
while len(o)%2: o.append(np.zeros_like(o[0]))
Image.fromarray(np.vstack([np.hstack(o[i:i+2]) for i in range(0,len(o),2)])).save(sys.argv[2])

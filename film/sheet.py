"""Contact sheet of composed frames: sheet.py KEYS out.png W cols sub t0 t1 step"""
import sys, numpy as np, cv2
from PIL import Image
import comp, renderkeys
K=renderkeys.Keys(sys.argv[1]); W=int(sys.argv[3]); H=W*9//16; cols=int(sys.argv[4]); sub=int(sys.argv[5]) or None
ts=np.arange(float(sys.argv[6]),float(sys.argv[7]),float(sys.argv[8])); ims=[]
for t in ts:
    im=comp.assemble(float(t),W,H,keys=K,sub=sub,frame_no=int(t*30)); im=np.ascontiguousarray(im); cv2.putText(im,f"{t:.2f}",(6,16),cv2.FONT_HERSHEY_SIMPLEX,.45,(255,190,90),1,cv2.LINE_AA); ims.append(im)
while len(ims)%cols: ims.append(np.zeros_like(ims[0]))
Image.fromarray(np.vstack([np.hstack(ims[i:i+cols]) for i in range(0,len(ims),cols)])).save(sys.argv[2])

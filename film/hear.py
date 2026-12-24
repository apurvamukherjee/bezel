"""Looks at a mix, since it can't be heard here: spectrogram, loudness, balance. hear.py mix.wav out.png [stemdir]"""
import sys, glob, os, numpy as np, soundfile as sf
from scipy import signal
from PIL import Image, ImageDraw
import timeline as T
x,sr=sf.read(sys.argv[1]); m=x.mean(1); n=4096; hop=int(sr*T.DURATION/1800)
f,t,S=signal.stft(m,sr,nperseg=n,noverlap=n-hop,boundary=None)
db=20*np.log10(np.abs(S)+1e-7)+20*np.log10(np.maximum(f,30)/1000)[:,None]*.5
ff=np.geomspace(30,18000,420); idx=np.interp(ff,f,np.arange(len(f)))
im=np.stack([np.interp(idx,np.arange(len(f)),db[:,k]) for k in range(db.shape[1])],1)[::-1]
im=np.clip((im+90)/65,0,1); g=(np.stack([im**.8,im**1.6,.25+.5*im*(1-im)],2)*255).astype(np.uint8)
im=Image.fromarray(g).resize((1800,420)); W=1800; H=420
out=Image.new('RGB',(W,H+200),(12,12,14)); out.paste(im,(0,0)); d=ImageDraw.Draw(out)
for b in range(26):
    X=b*W/25; d.line([(X,0),(X,H+200)],fill=(70,90,120) if b%2 else (150,170,210)); d.text((X+3,H+2),str(b),fill=(200,200,210))
w=int(.05*sr); e=np.sqrt((x[:len(x)//w*w].reshape(-1,w*2)**2).mean(1)); L=20*np.log10(e+1e-6)
pts=[(i*W/len(L),H+195-(max(l,-60)+60)*3.1) for i,l in enumerate(L)]; d.line(pts,fill=(255,180,80))
out.save(sys.argv[2])
bands=[(20,60),(60,120),(120,250),(250,500),(500,1000),(1000,2000),(2000,4000),(4000,8000),(8000,16000)]
print('bar rms  '+' '.join(f'{a:>6d}' for a,_ in bands))
P=np.abs(S)**2
for b in range(25):
    k=(t>=T.bar(b))&(t<T.bar(b+1)); seg=x[int(T.bar(b)*sr):int(T.bar(b+1)*sr)]
    print(f'{b:3d} {20*np.log10(np.sqrt((seg**2).mean())+1e-9):5.1f} '+' '.join(f'{10*np.log10(P[(f>=lo)&(f<hi)][:,k].sum(0).mean()+1e-12):6.1f}' for lo,hi in bands))
if len(sys.argv)>3:
    print('stem rms dB per bar'); 
    for p in sorted(glob.glob(sys.argv[3]+'/*.wav')):
        y,_=sf.read(p); print(f'{os.path.basename(p)[:-4]:8s}',' '.join(f'{20*np.log10(np.sqrt((y[int(T.bar(b)*sr):int(T.bar(b+1)*sr)]**2).mean())+1e-4):4.0f}' for b in range(25)))

import sys, numpy as np
from PIL import Image
src, outdir = sys.argv[1], sys.argv[2]
im = np.asarray(Image.open(src).convert("L")).astype(np.float32)/255
rows = im.mean(axis=1) > 0.02
bands=[]; start=None
for y,v in enumerate(rows):
    if v and start is None: start=y
    if not v and start is not None:
        if y-start>10: bands.append((start,y))
        start=None
print(bands)
for i,(a,b) in enumerate(bands):
    a=max(0,a-6); b=min(im.shape[0],b+6)
    band=im[a:b]
    cols=np.where(band.max(axis=0)>0.1)[0]
    band=band[:, max(0,cols[0]-6):cols[-1]+6]
    # alpha = luminance, levels so the body is solid and black is fully clear
    alpha=np.clip((band-0.08)/0.7,0,1)
    h,w=alpha.shape
    rgba=np.zeros((h,w,4),np.uint8); rgba[...,:3]=255; rgba[...,3]=(alpha*255).astype(np.uint8)
    img=Image.fromarray(rgba,"RGBA")
    img=img.resize((512, max(8,int(round(h*512/w)))), Image.LANCZOS)
    img.save(f"{outdir}/brush{i+1}.png", optimize=True)
    print(i+1, img.size)

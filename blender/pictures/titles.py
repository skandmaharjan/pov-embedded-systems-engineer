# glow, colour and words: python titles.py test|final [names]
import sys
import numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageEnhance,ImageChops
F=sys.argv[1]=='final'; W,H=1920,1080
SL={"station":("CODE THE LIGHTS ON A","SPACE STATION",(96,214,255),1.0,.72),"robots":("CODE THE LIGHTS IN A","ROBOT FACTORY",(110,255,140),1.0,.55),"rocket":("TINY COMPUTERS FLY","ROCKETS",(255,196,120),1.0,.6),"car":("TINY COMPUTERS RUN","SUPERCARS",(96,214,255),1.06,.6),"drone":("TINY COMPUTERS STEER","DRONES",(255,214,130),1.05,.55)}
WID={"station":1010,"robots":1010,"rocket":820,"car":960,"drone":760}
for n in(sys.argv[2:] or SL):
    a,b,col,sat,sh_=SL[n]; im=Image.open(n+('_render.png' if F else '_test.png')).convert('RGB').resize((W,H),Image.LANCZOS)
    x=np.asarray(im).astype(np.float32)/255; hot=np.clip((x.max(2,keepdims=True)-.80)/.20,0,1)*x; hi=Image.fromarray((hot*255).astype(np.uint8)); g=np.zeros_like(x)
    for r,k in((8,.30),(28,.26),(80,.24)): g+=np.asarray(hi.filter(ImageFilter.GaussianBlur(r))).astype(np.float32)/255*k
    x=1-(1-x)*(1-np.clip(g,0,1)); yy,xx=np.mgrid[0:H,0:W]; vig=1-.26*np.clip((((xx/W-.5)*1.15)**2+((yy/H-.5)*1.1)**2)*2.2,0,1)
    dk=sh_*np.clip(1-((xx/1500)**2+(yy/560)**2)**.5,0,1)**.9   # soft shade behind the words
    x=x*(vig*(1-dk))[...,None]; im=Image.fromarray((np.clip(x,0,1)*255).astype(np.uint8)); im=ImageEnhance.Contrast(ImageEnhance.Color(im).enhance(1.14*sat)).enhance(1.05)
    def fit(t,w):
        s=20
        while True:
            f=ImageFont.truetype('C:/Windows/Fonts/seguibl.ttf',s+2); q=f.getbbox(t)
            if q[2]-q[0]>w: f=ImageFont.truetype('C:/Windows/Fonts/seguibl.ttf',s); return f,f.getbbox(t)
            s+=2
    def put(t,X,Y,w,c):
        f,q=fit(t,w); l=Image.new('L',(W,H)); ImageDraw.Draw(l).text((X-q[0],Y-q[1]),t,font=f,fill=255); s=l.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(10)); im.paste((0,0,0),(0,8),s); im.paste(c,(0,0),l); return q[3]-q[1]
    w=WID[n]; h=put(a,70,62,w*.66,col); put(b,70,62+h+24,w,(255,255,255)); im.save(('slide_' if F else 't_')+n+'.png',optimize=F)
if not F:
    k=list(SL); sh=Image.new('RGB',(1920,1620))
    for i,n in enumerate(k): sh.paste(Image.open('t_'+n+'.png').resize((960,540),Image.LANCZOS),((i%2)*960,(i//2)*540))
    for i,n in enumerate(k): sh.paste(Image.open('t_'+n+'.png').resize((300,169),Image.LANCZOS),(970+(i%3)*310,1090+(i//3)*180))
    sh.save('sheet.png')

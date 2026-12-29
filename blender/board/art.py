import sys; sys.path.insert(0,'.')
from layout import *
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageChops
import numpy as np, random
random.seed(4)
S=40; w,h=int(W*S),int(H*S)          # drawn big, saved smaller
def px(x,y): return ((x+W/2)*S,(H/2-y)*S)
F=lambda mm,b=True: ImageFont.truetype("C:/Windows/Fonts/"+("arialbd.ttf" if b else "arial.ttf"),int(mm*S))
silk=Image.new("L",(w,h),0); gold=Image.new("L",(w,h),0); drl=Image.new("L",(w,h),0); dd=ImageDraw.Draw(drl); cop=Image.new("L",(w,h),0)
sd,gd,cd=(ImageDraw.Draw(i) for i in (silk,gold,cop))
def pad(x,y,a,b,r=.15):
    X,Y=px(x,y); gd.rounded_rectangle((X-a*S/2,Y-b*S/2,X+a*S/2,Y+b*S/2),r*S,fill=255)
def ring(x,y,o,d=gd): X,Y=px(x,y); d.ellipse((X-o*S,Y-o*S,X+o*S,Y+o*S),fill=255)
def text(x,y,s,mm=1.5,anchor="mm",rot=0,b=True):
    f=F(mm,b)
    if rot:
        bb=f.getbbox(s); im=Image.new("L",(bb[2]+8,bb[3]+8),0); ImageDraw.Draw(im).text((4,4),s,font=f,fill=255); im=im.rotate(rot,expand=True)
        X,Y=px(x,y); silk.paste(255,(int(X-im.width/2),int(Y-im.height/2)),im)
    else: sd.text(px(x,y),s,font=f,fill=255,anchor=anchor)
def box(x,y,a,b,t=.18):
    X,Y=px(x,y); sd.rounded_rectangle((X-a*S/2,Y-b*S/2,X+a*S/2,Y+b*S/2),.5*S,outline=255,width=int(t*S))
def trace(pts,mm=.28):   # 45-degree routed copper
    out=[pts[0]]
    for (x1,y1),(x2,y2) in zip(pts,pts[1:]):
        dx,dy=x2-x1,y2-y1; m=min(abs(dx),abs(dy))
        s=lambda v:(v>0)-(v<0)
        if abs(dx)>abs(dy): out+=[(x2-s(dx)*m,y1)]
        else: out+=[(x1,y2-s(dy)*m)]
        out+=[(x2,y2)]
    q=[px(*p) for p in out]; cd.line(q,fill=255,width=int(mm*S),joint="curve")
    for a in (q[0],q[-1]): cd.ellipse((a[0]-.3*S,a[1]-.3*S,a[0]+.3*S,a[1]+.3*S),fill=255)
mx,my=MCU; PX,PY=PROBE
L3,L1,R4,R2=-HX+P/2,-HX-P/2,HX-P/2,HX+P/2
def hole(x,y,o=.85,d=.5): ring(x,y,o); ring(x,y,d,dd)
# our own routing
for i in range(10):
    y=hdr_y(i); a=my+(4.5-i)*.7
    trace([(mx-6,a),(mx-11-i*.5,a),(L3,y)],.2); trace([(mx+6,a),(mx+10+i*.4,a),(R4,y)],.2)
    trace([(L1,y),(L1-2.2,y-1.2),(L1-2.2-.25*(i%4),y-5)],.2); trace([(R2,y),(R2+2.2,y-1.2),(R2+2.2+.25*(i%4),y-5)],.2)
for i in range(9):
    trace([(jx(i),JY-P/2),(jx(i)*.6-1,2.5),(mx-4+i*.9,my+6)],.2); trace([(jx(i),JY+P/2),(jx(i),JY+5+i*.35),(PX-5.5+i*1.3,PY-8.5)],.2)
for i in range(16):
    a,b=EDGE[i]; trace([b,(b[0]+1,b[1]+3.5+(i%5)*.5),(mx-5+i*.65,my-6)],.18)
for t,o in((LED1,-3),(LED2,-2),(LDR,3),(THERM,-5)): trace([t,(mx+o,my-6)],.25)
trace([S1,(S1[0]+5,S1[1]-3),(mx-6,my+3)],.22); trace([S2,(S2[0]-5,S2[1]-3),(mx+6,my+3)],.22); trace([RST,(RST[0],RST[1]-9),(jx(5),JY+P/2)],.22)
for i in range(12): trace([(PX+8.5,PY+(i-5.5)*.9),(PX+12+(i%4),PY+(i-5.5)*.9),(8+i*1.4,18+(i*7)%13)],.18)
for i in range(5): trace([(USB[0]+(i-2)*.65,48.5),(USB[0]+(i-2)*.65,45),(PX-3+i,PY+8.5)],.22)
for s in SOCK:
    for i in range(5): trace([(s[0]-3+i*1.27,s[1]),(s[0]-9-i*.6,s[1]-3+i),(jx(4+i%5),JY)],.18)
for _ in range(230):
    x,y=random.uniform(-27.5,27.5),random.uniform(-51,51); ring(x,y,.27,cd)
for x,y in HOLES: ring(x,y,2.5)
for x,y in FID: ring(x,y,1.5,dd); ring(x,y,.45)
for hx in(-1,1):
    for k in(-.5,.5):
        for i in range(10): ring(hx*HX+k*P,hdr_y(i),.85)
for i in range(9):
    for k in(-.5,.5): ring(jx(i),JY+k*P,.9)
for ps,c,n in STRIPS:
    for p in ps: ring(*p,.85)
for a,b in EDGE: hole(*a); hole(*b)
for p in THRU: hole(*p,1,.55)
def quad(cx,cy,n,pitch,r,l):
    for i in range(n):
        o=(i-(n-1)/2)*pitch
        for a in((cx+o,cy+r,pitch*.6,l),(cx+o,cy-r,pitch*.6,l),(cx+r,cy+o,l,pitch*.6),(cx-r,cy+o,l,pitch*.6)): pad(*a,.04)
quad(*MCU,16,.5,5.8,1.4); quad(*PROBE,25,.5,7.9,1.4)
for (cx,cy),r in((MCU,6.9),(PROBE,9)):
    for sx in(-1,1):
        for sy in(-1,1):
            X,Y=px(cx+sx*r,cy+sy*r); sd.line((X-sx*1.2*S,Y,X,Y,X,Y+sy*1.2*S),fill=255,width=6)
    X=px(cx-r+.4,cy+r+.7); sd.ellipse((X[0]-10,X[1]-10,X[0]+10,X[1]+10),fill=255)
for x,y,r,k in SMALL:
    d=.75
    for s in(-1,1): pad(x+(s*d if r==0 else 0),y+(0 if r==0 else s*d),*((.8,1) if r==0 else (1,.8)))
    box(x,y,*((2.9,1.5) if r==0 else (1.5,2.9)),.1)
for x,y,a,b,k in ICS:
    if k=="qfn":
        n=max(3,int(a/.55)); quad(x,y,n,.5,a/2+.15,.5)
    elif k=="so8":
        for i in range(4):
            for s in(-1,1): pad(x+s*2.9,y+(i-1.5)*1.27,1.3,.6)
    elif k=="sot":
        for i in(-1,0,1):
            for s in(-1,1): pad(*((x+i*.95,y+s*1.25) if a>b else (x+s*1.0,y+i*.65)),*((.5,.8) if a>b else (.8,.45)))
    elif k in("tant","xtal"):
        for s in(-1,1): pad(x+s*a*.42,y,1.1,b*.95)
    box(x,y,a+(3.6 if k=="so8" else 1.4),b+(2.2 if k=="sot" and a>b else 1.1),.1)
for x,y in(S1,S2):
    for s in(-1,1): pad(x,y+s*4.1,1.6,1)
for s in(-1,1): pad(RST[0]+s*4.1,RST[1],1,1.6)
for x,y in(LED1,LED2,PWR,DBG):
    for s in(-1,1):
        for t in(-.45,.45): pad(x+s*1.05,y+t,.7,.6)
    box(x,y,3.1,2.1,.1)
for s in(-1,1): pad(LDR[0]+s*1.6,LDR[1],.9,1.6)
for s in(-1,1): pad(THERM[0]+s*1.2,THERM[1],.8,1)
for x,y in SOCK:
    for i in range(5):
        for s in(-1,1): pad(x+(i-2)*1.27,y+s*3.2,.75,1.9)
    box(x,y,7.4,8.6,.12)
for s in(-1,1): pad(USB[0]+s*3.6,USB[1]-.6,1.2,2.2)
for i in range(5): pad(USB[0]+(i-2)*.65,47.3,.35,1.5,.03)
# labels
for i in range(10):
    y=hdr_y(i)
    text(L1-1.25,y,LEFT[i],1.25,"rm"); text(L3+1.25,y,LEFT2[i],1.25,"lm"); text(R4-1.25,y,RIGHT2[i],1.25,"rm"); text(R2+1.25,y,RIGHT[i],1.25,"lm")
for x,n in((L1,"J1"),(L3,"J3"),(R4,"J4"),(R2,"J2")): text(x,hdr_y(0)+2,n,1.25)
for i,n in enumerate(JUMP): text(jx(i),JY-P/2-2.3-len(n)*.40,n,1.3,rot=90)
box(0+(jx(0)+jx(8))/2,JY,9*P+.7,P*2+.7,.14)
for y0 in range(0,1): pass
for i in range(-28,29,2):
    if not(jx(0)-2<i<jx(8)+2) : X,Y=px(i,JY); sd.line((X-22,Y,X+22,Y),fill=255,width=7)
text(22.7,JY+1.2,"DEBUG",1.05); text(22.7,JY-1.2,"CHIP",1.05)
text(-21.4,4.7,"S1 PA18",1.3); text(S2[0]-5,S2[1]+1,"S2",1.6); text(S2[0]-4.6,S2[1]-1,"PB21",1.3); text(RST[0]-1,RST[1]-4.6,"RESET",1.7)
text(LED1[0]+2.1,LED1[1],"LED1",1.2,"lm") if False else None
text(LED1[0]+2.5,LED1[1]-.2,"LED1",1.1,rot=90); text(LED2[0]-.9,LED2[1]-2.1,"LED2",1.15)
text(PWR[0]+.5,PWR[1]-2,"PWR",1.1); text(DBG[0]+.7,DBG[1]+2,"DBG",1.1)
names={"J4":"PA0","J5":"PB22","J6":"PB26","J7":"PB27","J16":"PA22","J17":"PA27","J18":"PA26"}
for ps,c,n in STRIPS:
    if not n: continue
    xs=[p[0] for p in ps]; ys=[p[1] for p in ps]
    if n in names: text(xs[0],max(ys)+2.1,n,1.1); text(xs[0],max(ys)+3.9+(1.5 if n in("J5","J16","J7","J18") and 0 else 0),names[n],1.0,rot=90 if False else 0) if n in("J4","J6","J17") else text(xs[0],max(ys)+5.2,names[n],1.0)
    elif n in("J10","J11"):
        s=1 if n=="J11" else -1
        for p,l in zip(ps,("3V3" if s>0 else "5V","GND","GND")): text(p[0]-s*2.8,p[1],l,1.1)
        text(xs[0],max(ys)+2.1,n,1.1)
    elif n=="J13": text(xs[0]-2.1,sum(ys)/2,"A.PWR",1.0,rot=90); text(xs[0],max(ys)+2.1,n,1.1)
    else: text(xs[0],max(ys)+2.1,n,1.1)
text(THERM[0],THERM[1]+2.6,"TEMP",1.2); text(LDR[0]-.2,LDR[1]-2.3,"LIGHT",1.2)
for (a,b),(l,m) in zip(EDGE,EDGET):
    if l: text(b[0],b[1]+1.75,l,.92)
    if m: text(b[0],b[1]+3.0,m,.92)
for i in range(5):
    pass
box(sum(p[0] for p in THRU[:5])/5,sum(p[1] for p in THRU[:5])/5,2.6,13,.12)
text(THRU[2][0]-2.3,THRU[2][1],"ENCODER",1.0,rot=90)
for x in(0,1): text((SOCK[0][0]),SOCK[x][1]+5.0*(1 if x else -1),("DEBUG OUT" if x else "DEBUG IN"),1.1)
text(3.1,33.5,"VOLTPAD",2.9,rot=90); text(MCU[0],MCU[1]+8.4,"VOLT M0",1.2)
text(27.6,21.4,"VOLTPAD M0  REV B",1.1,rot=90)
from PIL import Image as _I
size=(2048,2048); hh=h//2
for half,(y0,y1) in (("",(0,hh)),("2",(hh,h))):
    a=lambda im:np.asarray(im.crop((0,y0,w,y1)).resize(size,Image.LANCZOS),float)[...,None]/255
    s,g,c,dr=a(silk),a(gold),a(cop),a(drl); g=g*(1-dr)
    n=np.random.default_rng(1).normal(0,1.2,size+(1,))
    base=np.array([13,34,58.]); copc=np.array([22,56,88.]); goldc=np.array([222,176,92.]); white=np.array([236,240,240.])
    col=base*(1-c)+copc*c+n; col=col*(1-g)+goldc*g; s2=s*(1-g)*(1-dr); col=col*(1-s2)+white*s2; col=col*(1-dr)+np.array([10,11,13.])*dr
    Image.fromarray(col.clip(0,255).astype('uint8')).save(f"pcb_color{half}.png")
    rough=.42*(1-c)+.36*c; rough=rough*(1-g)+.28*g; rough=rough*(1-s2)+.7*s2; rough=rough*(1-dr)+.9*dr
    mr=np.concatenate([np.zeros_like(g),rough,g],2); Image.fromarray((mr*255).astype('uint8')).save(f"pcb_mr{half}.png")
    hgt=np.asarray(Image.fromarray(((c*.45+g*.35+s2*.3-dr*.4+.4)/1.6*255).clip(0,255)[...,0].astype('uint8')).filter(ImageFilter.GaussianBlur(1.6)),float)/255*1.6
    gy,gx=np.gradient(hgt); nx,ny,nz=-gx*4,gy*4,np.ones_like(gx); l=np.sqrt(nx**2+ny**2+1)
    Image.fromarray(((np.stack([nx/l,ny/l,nz/l],2)*.5+.5)*255).astype('uint8')).save(f"pcb_normal{half}.png")
A,B=(Image.open(f"pcb_color{x}.png").resize((1160,1060)) for x in("","2"))
im=Image.new("RGB",(1160,2120)); im.paste(A,(0,0)); im.paste(B,(0,1060)); im.save("preview_art.png")

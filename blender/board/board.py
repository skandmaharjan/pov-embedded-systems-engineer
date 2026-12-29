import sys,os; sys.path.insert(0,os.getcwd())
from lib import *; import bake; from layout import *; import random
reset(); random.seed(2)
z=T/2
black=mat("BlackPlastic",(26,27,30),0,.55); epoxy=mat("ChipBody",(32,33,36),0,.7); steel=mat("Steel",(198,202,208),1,.28); goldm=mat("Gold",(226,180,92),1,.25)
tin=mat("Tin",(205,208,212),1,.35); tan=mat("CapTan",(176,140,100),0,.5); mark=mat("ChipPrint",(170,174,178),0,.7); cream=mat("LedCream",(236,234,224),0,.45); dark=mat("Dark",(9,9,11),0,.8); fr4=mat("BoardEdge",(36,52,48),0,.6)
pts=OUT
def holed(g,m,z0,z1,uv):
    bm=bmesh.new(); ov=[bm.verts.new((x,y,z0)) for x,y in pts]; es=[bm.edges.new((ov[i],ov[(i+1)%len(ov)])) for i in range(len(ov))]
    for x,y in HOLES:
        v=[bm.verts.new((x+1.75*math.cos(i*math.tau/20),y+1.75*math.sin(i*math.tau/20),z0)) for i in range(20)]; es+=[bm.edges.new((v[i],v[(i+1)%20])) for i in range(20)]
    bmesh.ops.triangle_fill(bm,edges=es,use_beauty=True)
    if z1!=z0:
        r=bmesh.ops.extrude_face_region(bm,geom=bm.faces[:]); bmesh.ops.translate(bm,vec=(0,0,z1-z0),verts=[v for v in r['geom'] if isinstance(v,bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    if z1==z0:
        for f in bm.faces:
            f.normal_update()
            if f.normal.z<0: f.normal_flip()
    if uv: bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(0,0,z0),plane_no=(0,1 if uv==2 else -1,0),clear_outer=True)
    l=bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for q in f.loops: q[l].uv=(q.vert.co.x/W+.5,(q.vert.co.y/(H/2)) if uv==1 else (q.vert.co.y/(H/2)+1))
    add(g,m,bm)

def topmat(sfx):
    pm=mat("PcbTop"+sfx,(255,255,255),0,.4); nt=pm.node_tree; b=nt.nodes["Principled BSDF"]
    def img(f,nc):
        n=nt.nodes.new("ShaderNodeTexImage"); n.image=bpy.data.images.load(os.path.abspath(f))
        if nc: n.image.colorspace_settings.name="Non-Color"
        n.extension='EXTEND'; return n
    c=img(f"pcb_color{sfx}.png",0); nt.links.new(c.outputs[0],b.inputs["Base Color"])
    mr=img(f"pcb_mr{sfx}.png",1); sp=nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(mr.outputs[0],sp.inputs[0]); nt.links.new(sp.outputs[1],b.inputs["Roughness"]); nt.links.new(sp.outputs[2],b.inputs["Metallic"])
    nn=img(f"pcb_normal{sfx}.png",1); nm=nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(nn.outputs[0],nm.inputs[1]); nt.links.new(nm.outputs[0],b.inputs["Normal"]); return pm
holed("PcbEdge",fr4,-z,z-.02,0); holed("PcbTop",topmat(""),z,z,1); holed("PcbTop2",topmat("2"),z,z,2)
def leg(g,x,y,ang,o,r,w,h=.7):
    Rm=Matrix.Translation((x,y,0))@Matrix.Rotation(ang,4,'Z')
    prof=[(r-.1,h+.15),(r+.35,h+.15),(r+.6,.2),(r+1.3,.2),(r+1.3,.04),(r+.5,.04),(r+.22,h),(r-.1,h)]
    bm=bmesh.new(); A=[bm.verts.new((p,o-w/2,z+q_)) for p,q_ in prof]; B=[bm.verts.new((p,o+w/2,z+q_)) for p,q_ in prof]
    bm.faces.new(A); bm.faces.new(B[::-1])
    for k in range(8): bm.faces.new((A[k],A[(k+1)%8],B[(k+1)%8],B[k]))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); add(g,tin,bm,Rm)
def chip(g,x,y,s,n,lines,gap,rz=0):
    box(g,epoxy,(x,y,z+.85),(s,s,1.4),.22); cyl(g,dark,(x-s/2+1.1,y+s/2-1.1,z+1.56),.45,.03,16)
    for i in range(n):
        for a in range(4): leg("ChipLegs",x,y,a*math.pi/2,(i-(n-1)/2)*.5,s/2,.24)
    for i,(t,sz) in enumerate(lines): text(g,mark,t,(x,y+(len(lines)-1)*gap/2-i*gap,z+1.555),sz,ext=.01)
chip("Chip",*MCU,10,16,[("VOLT M0",1.7),("32-BIT  80 MHz",1.1),("128K FLASH",1.1)],1.9); chip("DebugChip",*PROBE,14,25,[("DEBUG",2.2),("PROBE",2.2)],2.9)
half=len(SMALL)//2
for n,(x,y,r,k) in enumerate(SMALL):
    if k=='e': continue
    g="SmallA" if n<half else "SmallB"
    s=lambda a,b:(a,b,.5) if r==0 else (b,a,.5); e=(1,0) if r==0 else (0,1)
    for q_ in(-1,1): box(g,tin,(x+e[0]*q_*.72,y+e[1]*q_*.72,z+.28),s(.36,.86),.05,1)
    box(g,epoxy if k=='r' else tan,(x,y,z+.28),s(1.1,.8),.03,1)
yel=mat("TantYellow",(206,150,52),0,.5)
for x,y,a,b_,k in ICS:
    if k=="so8":
        box("Ics",epoxy,(x,y,z+.85),(a,b_+.4,1.4),.2); cyl("Ics",dark,(x-1.3,y+1.7,z+1.56),.3,.03,12)
        for i in range(4):
            for q_ in(0,math.pi): leg("Ics",x,y,q_,(i-1.5)*1.27,a/2,.42)
    elif k=="qfn": box("Ics",epoxy,(x,y,z+.45),(a,b_,.8),.06,1); cyl("Ics",dark,(x-a/2+.5,y+b_/2-.5,z+.86),.18,.02,10)
    elif k=="sot":
        box("Ics",epoxy,(x,y,z+.65),(a,b_,1),.12)
        for i in(-1,0,1):
            for s in(-1,1): box("Ics",tin,(x+i*.95,y+s*(b_/2+.3),z+.15) if a>b_ else (x+s*(a/2+.3),y+i*.65,z+.15),(.4,.7,.2) if a>b_ else (.7,.3,.2),.04,1)
    elif k=="coil": box("Ics",epoxy,(x,y,z+.7),(a,b_,1.3),.25); [box("Ics",tin,(x,y+s*(b_/2),z+.4),(a*.8,.4,.7),.05,1) for s in(-1,1)]
    elif k=="tant": box("Ics",yel,(x,y,z+.95),(a*.86,b_,1.7),.15); [box("Ics",tin,(x+s*a*.45,y,z+.5),(.35,b_*.7,.9),.05,1) for s in(-1,1)]
    elif k=="xtal": box("Ics",steel,(x,y,z+.45),(a,b_,.8),.18)
# micro-USB style port, off to the left like the real one
def rr(w,h,r,n=6):
    o=[]
    for cx,cy,a0 in((w/2-r,h/2-r,0),(-w/2+r,h/2-r,90),(-w/2+r,-h/2+r,180),(w/2-r,-h/2+r,270)):
        for k in range(n+1): a=math.radians(a0+k*90/n); o.append((cx+r*math.cos(a),cy+r*math.sin(a)))
    return o

ux,uy=USB; UZ=z+1.5; y1=H/2+.7; L=5.8
bm=bmesh.new(); oo,ii=rr(7.6,2.8,.7),rr(7.1,2.3,.5); n=len(oo)
f=lambda ps,yy:[bm.verts.new((ux+x,yy,q_+UZ)) for x,q_ in ps]
a,b2,c2,d2=f(oo,y1-L),f(oo,y1),f(ii,y1),f(ii,y1-L+.8)
for i in range(n):
    j=(i+1)%n
    for p,q_ in((a,b2),(b2,c2),(c2,d2)): bm.faces.new((p[i],p[j],q_[j],q_[i]))
bm.faces.new(a); bm.faces.new(d2); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); add("Usb",steel,bm)
box("Usb",black,(ux,y1-3,UZ+.45),(4.4,4,.6),.1)
for i in range(5): box("Usb",goldm,(ux+(i-2)*.65,y1-2.6,UZ+.12),(.32,2.8,.05))
for s in(-1,1): box("Usb",steel,(ux+s*4,uy-.6,z+.25),(.8,1.8,.5),.1)
# pins
def pin(g,x,y,h=8.2): box(g,goldm if g=="JumperPins" else tin,(x,y,z+h/2),(.64,.64,h),.14,1)
for s in(-1,1):
    for k in(-.5,.5):
        X=s*HX+k*P
        for i in range(10): pin("Headers",X,hdr_y(i),7.6); cyl("Headers",tin,(X,hdr_y(i),z+.2),.72,.4,12,r2=.45)
        box("Sockets",black,(X,HY,-z-2.4),(P-.04,10*P,4.7),.2,1)
def base(x,y): box("Jumpers",black,(x,y,z+1.25),(P-.06,P-.06,2.5),.35,1)
for i in range(9):
    for k in(-.5,.5): base(jx(i),JY+k*P); pin("JumperPins",jx(i),JY+k*P,8)
    box("Jumper_"+JUMP[i],mat("Cap"+("Red" if JUMP[i] in("5V","3V3") else "Black" if JUMP[i]=="GND" else "Yellow"),{"5V":(196,48,44),"3V3":(196,48,44),"GND":(34,35,38)}.get(JUMP[i],(236,184,50)),0,.45),(jx(i),JY,z+5.7),(P-.2,P*2-.2,6.2),.25)
for ps,c,nm_ in STRIPS:
    for p in ps: base(*p); pin("JumperPins",*p,8)
    if c:
        (xa,ya),(xb,yb)=ps[c[0]],ps[c[1]]; cx,cy=(xa+xb)/2,(ya+yb)/2; vert=abs(yb-ya)>abs(xb-xa); lg=P*2-.25
        box("Jumpers",black,(cx,cy,z+5.6),(P-.25,lg,6) if vert else (lg,P-.25,6),.25,1)
        box("JumperPins",tin,(cx,cy,z+8.62),(.35,2.9,.12) if vert else (2.9,.35,.12),.03,1)
# 10-pin debug sockets
for x,y in SOCK:
    box("Sockets",black,(x,y,z+.7),(6.4,4.4,1.2),.15,1)
    for s in(-1,1): box("Sockets",black,(x,y+s*2,z+2.7),(6.4,.5,3.4),.12,1); box("Sockets",black,(x+s*3.05,y,z+2.7),(.4,4.4,3.4),.1,1)
    for i in range(5):
        for s in(-1,1): box("JumperPins",goldm,(x+(i-2)*1.27,y+s*.63,z+2.4),(.42,.42,3),.08,1); box("JumperPins",tin,(x+(i-2)*1.27,y+s*3.1,z+.2),(.42,1.8,.3),.04,1)
# edge buttons: cream body, a plunger that sticks out over the side
def ebutton(n,x,y,d,col):
    al=(abs(d[1]),abs(d[0])); S_=lambda a,b_,c:(a*abs(d[0])+b_*al[0],a*abs(d[1])+b_*al[1],c)
    box("Buttons",cream,(x,y,z+1.75),S_(2.7,6.8,3.3),.2); box("Buttons",steel,(x-d[0]*1.42,y-d[1]*1.42,z+1.9),S_(.18,5.6,2.8),.05,1)
    for s in(-1,1): box("Buttons",tin,(x+al[0]*s*3.8,y+al[1]*s*3.8,z+.3),S_(1.1,1.2,.5),.06,1)
    box(n,mat("Cap"+n,col,0,.4),(x+d[0]*1.95,y+d[1]*1.95,z+1.8),S_(1.7,2.9,1.5),.2)
ebutton("ButtonS1",*S1,(-1,0),(54,56,62)); ebutton("ButtonS2",*S2,(1,0),(54,56,62)); ebutton("ButtonReset",*RST,(0,1),(196,48,44))
def led(n,x,y,w=2.1,d=1.4,lens=1.3):
    box("Buttons",cream,(x,y,z+.35),(w,d,.65),.08,1)
    for s in(-1,1): box("Buttons",tin,(x+s*w/2,y,z+.25),(.35,d*.9,.45),.05,1)
    box(n,mat(n,(240,238,228),0,.2),(x,y,z+.78),(lens,d*.8,.3),.1)
led("Led1",*LED1); led("LedRgb",*LED2,2.1,2,1.5); led("LedPower",*PWR); led("LedDebug",*DBG)
box("Buttons",epoxy,(*LDR,z+.6),(2.4,2.2,1.1),.12); box("LightSensor",mat("LightSensor",(52,40,66),0,.12),(*LDR,z+1.18),(1.5,1.5,.2),.06); [box("Buttons",tin,(LDR[0]+s*1.6,LDR[1],z+.15),(.8,1.4,.25),.05,1) for s in(-1,1)]
box("Buttons",epoxy,(*THERM,z+.35),(1.7,.9,.6),.06,1); [box("Buttons",tin,(THERM[0]+s*1,THERM[1],z+.3),(.4,.9,.55),.05,1) for s in(-1,1)]
# feet
nyl=mat("Nylon",(226,228,226),0,.5)
for x,y in HOLES[2:]: cyl("Standoffs",nyl,(x,y,-z-2.5),2.6,5,6); cyl("Standoffs",nyl,(x,y,z+1.4),1.6,2.8,20,r2=1.1,bev=.3); cyl("Standoffs",nyl,(x,y,z+.25),2.3,.5,20,bev=.15)
# cable (its own part so the lesson can move it). bench heights minus 8.8 because the board is raised
cable=mat("CableBlack",(24,25,28),0,.55)
box("UsbCable",black,(ux,H/2+14,UZ),(10.4,19,6.4),2.2); box("UsbCable",steel,(ux,H/2+2.4,UZ),(6.8,6,1.9),.4)
tube("UsbCable",cable,[(ux,H/2+22,UZ),(ux,H/2+58,UZ-3),(46,150,-2.8),(128,200,-3.8),(110,300,-.8)],2.4,res=14)
obs=bake.join(.01); bake.bake_all(obs,os.path.abspath("baked")); bake.export(os.path.abspath("Board.glb"),obs)

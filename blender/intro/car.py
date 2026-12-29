# The sports car (version 2). Runs inside models.py. front = +x, left = +y, up = +z, metres
from mathutils.bvhtree import BVHTree
paint=mat("CarPaint",(158,8,18),.25,.17); glass=mat("CarGlass",(14,17,21),0,.04,alpha=.45); tr=mat("CarTrim",(15,16,18),0,.38); gloss=mat("CarGloss",(7,8,10),0,.08)
rim=mat("Rim",(120,124,130),.9,.28); lip=mat("RimLip",(205,208,214),.95,.2); cal=mat("Caliper",(236,176,24),0,.35); seat=mat("Seat",(34,34,38),0,.7); red2=mat("SeatRed",(140,20,26),0,.65); chrome=mat("Chrome",(200,203,208),1,.15)
def pchip(tab):
    tab=sorted(tab); X=[a for a,_ in tab]; Y=[b for _,b in tab]; n=len(X); H=[X[i+1]-X[i] for i in range(n-1)]; D=[(Y[i+1]-Y[i])/H[i] for i in range(n-1)]; M=[D[0]]+[0 if D[i-1]*D[i]<=0 else 2*D[i-1]*D[i]/(D[i-1]+D[i]) for i in range(1,n-1)]+[D[-1]]
    def f(x):
        x=min(max(x,X[0]),X[-1]); i=max(0,min(n-2,next((k-1 for k in range(1,n) if x<=X[k]),n-2))); h=H[i]; t=(x-X[i])/h
        return (1+2*t)*(1-t)**2*Y[i]+t*(1-t)**2*h*M[i]+t*t*(3-2*t)*Y[i+1]+t*t*(t-1)*h*M[i+1]
    return f
W =pchip([(-2.27,.90),(-1.9,.955),(-1.36,.985),(-.8,.955),(-.2,.925),(.5,.915),(1.0,.93),(1.36,.955),(1.9,.93),(2.27,.86)])
FT=pchip([(2.27,.555),(1.95,.665),(1.6,.755),(1.36,.79),(.9,.795),(.4,.79),(-.4,.82),(-.9,.885),(-1.36,.945),(-1.8,.95),(-2.27,.94)])
HC=pchip([(2.27,.555),(1.95,.635),(1.6,.70),(1.36,.735),(.9,.785),(.4,.79),(-.8,.84),(-1.4,.915),(-1.9,.955),(-2.15,.985),(-2.27,1.0)])
SH=pchip([(2.27,.49),(1.95,.585),(1.6,.665),(1.36,.695),(.9,.71),(.3,.725),(-.4,.755),(-.9,.81),(-1.36,.85),(-1.9,.85),(-2.27,.83)])
BO=pchip([(2.27,.165),(1.9,.13),(1.2,.125),(-1.2,.13),(-1.85,.16),(-2.27,.26)])
g2=lambda x,c,s: math.exp(-((x-c)/s)**2)
def bow(x,y): 
    if x>1.3: return -.34*((x-1.3)/.97)**2*(abs(y)/.9)**2.4
    if x<-1.5: return .15*((-1.5-x)/.77)**2*(abs(y)/.9)**2.6
    return 0
def ring(x):
    w,ft,hc,sh,b=W(x),FT(x),HC(x),SH(x),BO(x); fl=.036*(g2(x,1.36,.40)+1.25*g2(x,-1.36,.42)); wa=.045*g2(x,-.35,.75)   # wheel bulges, pinched waist
    c=[(0,b),(.5*w,b),(.86*w,b),(.935*w,b+.035),(.965*w+fl*.6,b+.13),(.965*w+fl-wa*.7,b+.13+(sh-b-.13)*.35),(.975*w+fl-wa,b+.13+(sh-b-.13)*.62),(w+fl,sh-.045),(w+fl-.004,sh-.012),(w+fl-.03,sh+.016),(.90*w+fl*.6,(sh+ft)/2+.03),(.80*w,ft+.006),(.70*w,ft-.002),(.56*w,hc+(ft-hc)*.25),(.36*w,hc+.004),(.16*w,hc+.010),(0,hc+.012)]
    e=max(0,(abs(x)-2.17)/.10); e=e*e
    out=[]
    for i in range(len(c)-1):     # smooth curve through the control points, sharp at the shoulder line
        p0,p1,p2,p3=c[max(i-1,0)],c[i],c[i+1],c[min(i+2,len(c)-1)]
        if i==8: p0=p1
        if i==7: p3=p2
        for k in range(2):
            t=k/2; q=[.5*(2*p1[j]+(p2[j]-p0[j])*t+(2*p0[j]-5*p1[j]+4*p2[j]-p3[j])*t*t+(3*p1[j]-p0[j]-3*p2[j]+p3[j])*t**3) for j in(0,1)]; out.append(q)
    out.append(list(c[-1])); zm=(b+hc)/2
    return [(y*(1-.022*e),z-(z-zm)*.055*e) for y,z in out]
xs=[-2.27+.02*i for i in range(6)]+[-2.17+i*4.34/88 for i in range(1,88)]+[2.17+.02*i for i in range(6)]
bm=bmesh.new(); rows=[]
for x in xs:
    h=ring(x); rows.append([bm.verts.new((x+bow(x,y),y,z)) for y,z in h]+[bm.verts.new((x+bow(x,y),-y,z)) for y,z in h[-2:0:-1]])
n=len(rows[0]); half=n//2
for a,b in zip(rows,rows[1:]):
    for i in range(n): bm.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i]))
for R,x,s in((rows[-1],2.27,1),(rows[0],-2.27,-1)):   # front and back faces as a curved grid
    col=lambda i: R[i%n]; K=8
    up=[(half-i)%n for i in range(-half//1,half+1)] if 0 else None
    # pair bottom points with top points at the same place across the car
    bot=[R[i] for i in range(0,half+1)]; prev=None; Lp=half//2
    side=[]
    for sg in(1,-1):
        grid=[]
        for k in range(0,9):   # k = across, 0 = middle
            i=round(k*8/8); lo=R[(sg*i)%n]; hi_i=half-round(k*(half-16)/8)
            hi=R[(sg*hi_i)%n]; grid.append((lo,hi))
        side.append(grid)
    capv={}
    for sg,grid in zip((1,-1),side):
        for k,(lo,hi) in enumerate(grid):
            if k==0 and sg==-1: capv[(sg,0)]=capv[(1,0)]; continue
            c=[lo]
            for j in range(1,K):
                t=j/K; p=lo.co.lerp(hi.co,t); p.x=x+bow(x,p.y)+s*(.035*math.sin(pi*t)+ (.0 if s>0 else .02*t)); c.append(bm.verts.new(p))
            capv[(sg,k)]=c+[hi]
    for sg in(1,-1):
        for k in range(8):
            a,b=capv[(sg,k)],capv[(sg,k+1)]
            for j in range(K): 
                if len({a[j],a[j+1],b[j+1],b[j]})==4: bm.faces.new((a[j],a[j+1],b[j+1],b[j]))
        # leftover ring points down the side
        a=capv[(sg,8)]; i0=8; i1=16; ringpts=[R[(sg*i)%n] for i in range(i0,i1+1)]
        for j in range(K): 
            q=(a[j],a[j+1],ringpts[j+1],ringpts[j]); u=[]; [u.append(v) for v in q if v not in u]
            if len(u)>=3: bm.faces.new(u)
        # top: ring points skipped between pairs
        for k in range(8):
            ia=half-round(k*(half-16)/8); ib=half-round((k+1)*(half-16)/8)
            if ia-ib>1: bm.faces.new([R[(sg*i)%n] for i in range(ib,ia+1)])
for _ in range(6): bmesh.ops.smooth_vert(bm,verts=[v for v in bm.verts if abs(v.co.x)>1.85 and abs(v.co.y)>.62 and .30<v.co.z<.56 and v.co.x>0],factor=.5,use_axis_x=True,use_axis_y=True,use_axis_z=True)
bmesh.ops.recalc_face_normals(bm,faces=bm.faces); body=add("CarBody",paint,bm); body.data.materials.append(tr)
WX=((1.36,.345),(-1.36,.36))
def cut(b2):   # what the cutter leaves behind is black
    me=bpy.data.meshes.new("c"); bmesh.ops.recalc_face_normals(b2,faces=b2.faces); b2.to_mesh(me); b2.free(); me.materials.append(tr); c=bpy.data.objects.new("c",me); bpy.context.collection.objects.link(c)
    q=body.modifiers.new("b","BOOLEAN"); q.object=c; q.solver='EXACT'; q.material_mode='TRANSFER'; bpy.context.view_layer.objects.active=body; bpy.ops.object.modifier_apply(modifier="b"); bpy.data.objects.remove(c)
def prism(pts,frm,to,mx):   # polygon (a,b) pushed along the third axis
    b=bmesh.new(); A=[b.verts.new(mx(p,q,frm)) for p,q in pts]; B=[b.verts.new(mx(p,q,to)) for p,q in pts]; b.faces.new(A); b.faces.new(B[::-1])
    for i in range(len(pts)): j=(i+1)%len(pts); b.faces.new((A[i],B[i],B[j],A[j]))
    return b
for x,r in WX:
    for sd in(-1,1): b2=bmesh.new(); bmesh.ops.create_cone(b2,cap_ends=True,segments=64,radius1=r+.042,radius2=r+.042,depth=.5); bmesh.ops.transform(b2,matrix=T((x,sd*.95,r))@Rm(90,'X'),verts=b2.verts); cut(b2)
yz=lambda y,z,x:(x,y,z)
cut(prism([(-.40,.205),(.40,.205),(.46,.30),(.40,.375),(-.40,.375),(-.46,.30)],2.10,2.6,yz))          # middle grille
for sd in(-1,1):
    cut(prism([(sd*.55,.22),(sd*.82,.235),(sd*.86,.43),(sd*.74,.40),(sd*.53,.33)],1.93,2.6,yz))     # corner intakes
    cut(prism([(-.60,.60),(-.86,.74),(-.93,.70),(-.90,.42),(-.80,.38)],sd*.80,sd*1.3,lambda x,z,y:(x,y,z)))     # intake behind the door
    cut(prism([(sd*.34,.76),(sd*.80,.73),(sd*.82,.63),(sd*.36,.63)],-2.262,-2.6,yz)) if 0 else None
cut(prism([(-.70,.10),(.70,.10),(.62,.43),(-.62,.43)],-1.95,-2.7,yz))                                    # diffuser tunnel
# split the black faces into the trim part
bm=bmesh.new(); bm.from_mesh(body.data); b3=bm.copy(); bmesh.ops.delete(b3,geom=[f for f in b3.faces if f.material_index==0],context='FACES'); bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.material_index!=0],context='FACES')
for q in(bm,b3): bmesh.ops.triangulate(q,faces=[f for f in q.faces if len(f.verts)>4]); 
for f in b3.faces: f.material_index=0
TREE=BVHTree.FromBMesh(bm); bm.to_mesh(body.data); bm.free(); body.data.materials.clear(); body.data.materials.append(paint); add("CarTrim",tr,b3)
# --- things that hug the body
def hit(p,d):
    o=Vector(p)-Vector(d)*4; h=TREE.ray_cast(o,Vector(d)); return (h[0],h[1] if h[1].dot(Vector(d))<0 else -h[1]) if h[0] else None
F,Bk,Up,Lf,Rt=(-1,0,0),(1,0,0),(0,0,-1),(0,-1,0),(0,1,0)
def dense(pts,step=.03):
    o=[]
    for a,b in zip(pts,pts[1:]):
        a,b=Vector(a),Vector(b); k=max(1,round((b-a).length/step)); o+=[a.lerp(b,i/k) for i in range(k)]
    return o+[Vector(pts[-1])]
def smooth(pts,k=6):
    P=[Vector(p) for p in pts]; o=[]
    for i in range(len(P)-1):
        a,b,c,d=P[max(i-1,0)],P[i],P[i+1],P[min(i+2,len(P)-1)]
        for j in range(k): t=j/k; o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    return o+[P[-1]]
def seam(pts,d,w=.0045,m=tr,g="CarTrim",off=.0012,curve=False):   # a thin line lying on the body = a panel gap
    H=[hit(p,d) for p in(smooth(pts) if curve else dense(pts))]; H=[h for h in H if h]; b=bmesh.new(); pv=None
    for i,(p,q) in enumerate(H):
        t=(H[min(i+1,len(H)-1)][0]-H[max(i-1,0)][0]).normalized(); s=t.cross(q).normalized()*w; c=[b.verts.new(p+s+q*off),b.verts.new(p-s+q*off)]
        if pv and (p-H[i-1][0]).length<.15: b.faces.new((pv[0],c[0],c[1],pv[1]))
        pv=c
    for f in b.faces:
        f.normal_update(); k=min(H,key=lambda h:(h[0]-f.calc_center_median()).length)[1]
        if f.normal.dot(k)<0: f.normal_flip()
    add(g,m,b)
def patch(lo,up,d,m,g="CarTrim",off=.004,nu=16,nv=4):   # a panel that follows the body, between two lines
    A,B=smooth(lo),smooth(up); b=bmesh.new(); R=[]
    for i in range(nu+1):
        u=i/nu; a=A[min(len(A)-1,round(u*(len(A)-1)))]; c=B[min(len(B)-1,round(u*(len(B)-1)))]; r=[]
        for j in range(nv+1):
            h=hit(a.lerp(c,j/nv),d); r.append(b.verts.new(h[0]+h[1]*off) if h else None)
        R.append(r)
    for a,c in zip(R,R[1:]):
        for j in range(nv):
            q=(a[j],c[j],c[j+1],a[j+1])
            if all(q): 
                f=b.faces.new(q); f.normal_update()
                if f.normal.dot(Vector(d))>0: f.normal_flip()
    add(g,m,b)
for sd,d in((1,Lf),(-1,Rt)):
    y=0
    seam([(.80,y,.26),(.84,y,.45),(.83,y,.62),(.78,y,.735)],d,curve=True); seam([(.80,y,.26),(-.40,y,.265)],d); seam([(-.40,y,.265),(-.56,y,.36),(-.60,y,.55),(-.60,y,.66),(-.56,y,.785)],d,curve=True)   # door
    patch([(-.30,y,.625),(-.44,y,.632)],[(-.30,y,.650),(-.44,y,.657)],d,gloss,nu=4,nv=1); seam([(1.70,y,.60),(1.82,y,.60)],d); seam([(-1.72,y,.62),(-2.02,y,.66)],d)   # handle, bumper joins
    seam([(.99,y,.42),(.93,y,.60)],d,.008,gloss); seam([(.955,y,.42),(.895,y,.60)],d,.008,gloss)   # slits behind the front wheel
    # headlights: glossy cover, bright line on top, three lamps
    lo=[(0,sd*.50,.452),(0,sd*.62,.468),(0,sd*.74,.498),(0,sd*.86,.545)]; up=[(0,sd*.49,.482),(0,sd*.62,.515),(0,sd*.76,.560),(0,sd*.875,.615)]
    patch(lo,up,F,gloss,off=.005,nu=20,nv=4)
hg=glow("HeadLights",(236,244,255),18); tg=glow("TailLights",(255,22,16),12)
for sd in(1,-1):
    seam([(0,sd*(.50+.375*i/14),.480+.128*(i/14)**1.35) for i in range(15)],F,.0055,hg,"HeadLights",.011)
    for i in range(3):
        yy=sd*(.575+.085*i); zz=.484+.020*i+.003*i*i; h=hit((0,yy,zz),F); boxm("CarTrim",chrome,(.012,.062,.034),T(h[0]+h[1]*.006)@h[1].to_track_quat('X','Z').to_matrix().to_4x4(),.006,2); boxm("HeadLights",hg,(.012,.040,.020),T(h[0]+h[1]*.011)@h[1].to_track_quat('X','Z').to_matrix().to_4x4(),.005,2)
    seam([(1.13,sd*.68,0),(1.45,sd*.60,0),(1.80,sd*.50,0),(1.98,sd*.40,0),(2.04,sd*.20,0),(2.06,0,0)],Up,curve=True)      # bonnet
    patch([(1.62,sd*.20,0),(1.50,sd*.40,0)],[(1.54,sd*.20,0),(1.40,sd*.40,0)],Up,gloss,nu=8,nv=2)                 # bonnet vents
    seam([(1.95,sd*.12,0),(1.35,sd*.20,0),(1.10,sd*.22,0)],Up,.003,paint,"CarBody",.004,curve=True)
    seam([(-1.66,sd*.60,0),(-1.95,sd*.66,0),(-2.20,sd*.68,0)],Up,curve=True)
    patch([(0,sd*.02,.70),(0,sd*.45,.70),(0,sd*.80,.715)],[(0,sd*.02,.83),(0,sd*.45,.83),(0,sd*.82,.815)],Bk,gloss,off=.005,nu=18,nv=4)     # rear lamp panel
    seam([(0,sd*.86*i/16,.800-.02*(i/16)**2) for i in range(17)],Bk,.007,tg,"TailLights",.012)
    for i in range(4): seam([(0,sd*(.50+.075*i),.725),(0,sd*(.53+.075*i),.765)],Bk,.010,tg,"TailLights",.012)
seam([(0,-.66,.60),(0,0,.59),(0,.66,.60)],Bk,curve=True)
patch([(0,-.26,.475),(0,.26,.475)],[(0,-.26,.585),(0,.26,.585)],Bk,tr,nu=6,nv=2)
# lower body parts
for i in range(6): box("CarTrim",gloss,(2.13,0,.222+i*.027),(.03,.86,.006),0)
for i in range(13): box("CarTrim",gloss,(2.135,-.42+i*.07,.29),(.02,.006,.17),0)
for sd in(-1,1):
    for i in range(3): box("CarTrim",gloss,(1.99,sd*.69,.265+i*.045),(.05,.30,.008),0)
def lipshape(z0,z1,x0,k):    # splitter that follows the nose
    P=[(2.27+bow(2.27,y)+k,y) for y in [(-.86+1.72*i/20) for i in range(21)]]; poly("CarTrim",tr,P+[(x0,.86),(x0,-.86)],z0,z1,.004)
lipshape(.118,.136,1.72,.045)
for sd in(-1,1): boxm("CarTrim",tr,(1.93,.08,.04),T((0,sd*.915,.135)),.014); boxm("CarTrim",tr,(1.88,.012,.030),T((-.02,sd*.948,.155)),.005)
box("CarTrim",tr,(0,0,.125),(3.4,1.5,.03),.01)
for i in range(7): boxm("CarTrim",tr,(.34,.012,.13),T((-2.10,-.48+i*.16,.235))@Rm(12,'Y'),.003)
boxm("CarTrim",tr,(.42,1.24,.02),T((-2.06,0,.31))@Rm(16,'Y'),.004)
for sd in(-1,1):
    for q in(.36,.49): lathe("CarTrim",chrome,[(.040,-.10),(.050,-.10),(.052,.05),(.044,.052),(.040,.03),(.038,-.08),(0,-.08)],24,T((-2.27,sd*q,.385))@Rm(-90,'Y'))
for sd in(-1,1):   # mirrors
    b=bmesh.new(); bmesh.ops.create_uvsphere(b,u_segments=20,v_segments=12,radius=1); bmesh.ops.transform(b,matrix=T((.66,sd*1.00,.93))@Rm(-10*sd,'Z')@Matrix.Diagonal((.095,.125,.062,1)),verts=b.verts)
    bmesh.ops.bisect_plane(b,geom=b.verts[:]+b.edges[:]+b.faces[:],plane_co=(.615,0,0),plane_no=(-1,0,0),clear_outer=True); add("CarBody",paint,b)
    boxm("CarTrim",chrome,(.006,.19,.085),T((.618,sd*1.0,.93)),.02,3); boxm("CarTrim",tr,(.07,.20,.018),T((.68,sd*.86,.885))@Rm(18*sd,'X'),.006)
# --- cabin: one curved shell; roof rail runs along its corner
CT=pchip([(1.18,.775),(.95,.885),(.6,1.040),(.3,1.140),(.05,1.180),(-.2,1.190),(-.5,1.172),(-.85,1.115),(-1.2,1.030),(-1.5,.955),(-1.68,.905)])
CW=pchip([(1.18,.70),(.8,.785),(.3,.815),(-.4,.815),(-.9,.78),(-1.3,.71),(-1.68,.60)]); CR=pchip([(1.18,.685),(.8,.665),(.3,.595),(-.2,.565),(-.7,.545),(-1.2,.50),(-1.68,.45)])
NX=64; cx=[-1.68+i*2.86/NX for i in range(NX+1)]; cols=[]; NS,NT=7,9
def csec(x):
    t,wb,wr=CT(x),CW(x),CR(x); zb=min(FT(x)-.03,t-.004); zc=zb+(t-zb)*.90; L=math.hypot(wb-wr,zc-zb); s=[0,min(.03,L*.2),L*.35,L*.6,max(L-.075,L*.62),max(L-.035,L*.8),L]; o=[]
    for q in s: u=q/max(L,1e-6); o.append((wb+(wr-wb)*u+.030*math.sin(pi*u)*min(1,L/.3),zb+(zc-zb)*u))
    for k in range(1,NT+1): u=[0,.045,.10,.24,.38,.52,.66,.80,.92,1][k]; o.append((wr*(1-u),zc+(t-zc)*math.sin(u*pi/2)**.9))
    return o
HU=[0,.08,.35,.6,.85,.95,1]
def pt(x,j):   # window edges lean back smoothly instead of standing upright
    u=HU[j] if j<NS-1 else 1; x2=x+.30*u*g2(x,-.62,.34) if j<NS-1 else x+.30*g2(x,-.62,.34)*max(0,1-(j-NS+1)/2.5)
    y,z=csec(x2)[j]; return Vector((x2+.10*max(0,(x2-.2))*(1-(abs(y)/.7)**2)*.9,y,z))
P=[[pt(x,j) for j in range(NS+NT-0)] for x in cx]
gp,gg=bmesh.new(),bmesh.new(); VS={}
def quad(b,ps): 
    v=[b.verts.new(p) for p in ps]; f=b.faces.new(v); return f
edge=[]
for sd in(1,-1):
    for i in range(NX):
        xm=(cx[i]+cx[i+1])/2
        for j in range(len(P[0])-1):
            side=j<NS-1; k=j-(NS-1)
            if side: isg=1<=j<=3 and -.80<xm<1.02 and not(-.42<xm<-.36)      # side windows and the pillar between
            else: isg=k>=2 and (xm>.36 or -1.50<xm<-.62)
            ps=[P[i][j],P[i+1][j],P[i+1][j+1],P[i][j+1]]; ps=[Vector((p.x,p.y*sd,p.z)) for p in ps]; b=gg if isg else gp
            quad(b,ps if sd>0 else ps[::-1])
for b in(gp,gg):
    bmesh.ops.remove_doubles(b,verts=b.verts,dist=1e-4); bmesh.ops.recalc_face_normals(b,faces=b.faces)
    if sum(f.normal.dot(f.calc_center_median()-Vector((-.2,0,.6))) for f in b.faces)<0: bmesh.ops.reverse_faces(b,faces=b.faces)
# black rubber line around every window
nrm={}; b=bmesh.new(); gg.normal_update()
for e in gg.edges:
    if len(e.link_faces)==1:
        a,c=e.verts; f=e.link_faces[0]; q=f.normal; s=(c.co-a.co).cross(q).normalized(); s=s if s.dot(f.calc_center_median()-a.co)>0 else -s
        fc=b.faces.new([b.verts.new(v) for v in(a.co+q*.0015-s*.004,c.co+q*.0015-s*.004,c.co+q*.0015+s*.016,a.co+q*.0015+s*.016)]); fc.normal_update()
        if fc.normal.dot(q)<0: fc.normal_flip()
add("CarTrim",gloss,b)
for v in gg.verts: v.co-=v.normal*.003
bmesh.ops.solidify(gp,geom=gp.faces[:],thickness=.012); add("CarBody",paint,gp); add("CarGlass",glass,gg)
for sd in(-1,1): tube("CarTrim",tr,[(1.24,sd*.10-.18,.800),(1.13,sd*.10+.05,.835),(1.10,sd*.10+.30,.832)],.007,6,4)   # wipers
# inside
boxm("CarTrim",seat,(2.6,1.24,.02),T((-.15,0,.80)),0); boxm("CarTrim",seat,(.34,1.20,.10),T((.72,0,.83))@Rm(10,'Y'),.03,2)
for sd in(-1,1):
    boxm("CarTrim",seat,(.13,.44,.30),T((-.36,sd*.32,.90))@Rm(-14,'Y'),.05,3); boxm("CarTrim",red2,(.02,.20,.26),T((-.285,sd*.32,.90))@Rm(-14,'Y'),.008,2); boxm("CarTrim",seat,(.10,.24,.12),T((-.43,sd*.32,1.075))@Rm(-14,'Y'),.04,3)
b=bmesh.new(); R=.155
lathe("CarTrim",tr,[(R-.014,0),(R,.014),(R+.014,0),(R,-.014),(R-.014,0)],28,T((.42,.32,.90))@Rm(68,'Y')); boxm("CarTrim",seat,(.02,.28,.05),T((.42,.32,.90))@Rm(-22,'Y'),.005); b.free()
# --- wheel (one, at the origin; axis = y, same on both sides)
pr=[(.255,-.128),(.268,-.137),(.318,-.137),(.340,-.122),(.349,-.105)]
for gy in(-.062,-.021,.021,.062): pr+=[(.350,gy-.006),(.342,gy-.005),(.342,gy+.005),(.350,gy+.006)]
pr+=[(.349,.105),(.340,.122),(.318,.137),(.268,.137),(.255,.128),(.245,0),(.255,-.128)]
lathe("Wheel",rubber,pr,64,Rm(90,'X'))
for s in(-1,1): lathe("Wheel",lip,[(.250,s*.10),(.262,s*.128),(.266,s*.132),(.262,s*.134),(.250,s*.126),(.240,s*.07),(.238,0)],64,Rm(-90,'X'))
def spoke(a0,a1,s):
    r=[(.045,.034,.030,.050),(.13,.020,.024,.066),(.245,.016,.020,.112)]; b=bmesh.new(); pv=None
    for q,(rad,wd,dp,yy) in enumerate(r):
        a=math.radians(a0+(a1-a0)*(q/2)**.8); u=Vector((math.cos(a),0,math.sin(a))); v=Vector((-math.sin(a),0,math.cos(a))); c=u*rad+Vector((0,s*yy,0)); Y=Vector((0,s,0))
        cs=[b.verts.new(c+v*wd-Y*dp),b.verts.new(c+v*wd),b.verts.new(c+v*wd*.6+Y*.006),b.verts.new(c-v*wd*.6+Y*.006),b.verts.new(c-v*wd),b.verts.new(c-v*wd-Y*dp)]
        if pv:
            for i in range(6): b.faces.new((pv[i],pv[(i+1)%6],cs[(i+1)%6],cs[i]))
        pv=cs
    bmesh.ops.recalc_face_normals(b,faces=b.faces); add("Wheel",rim,b)
for s in(-1,1):
    for i in range(5): spoke(72*i,72*i+15,s); spoke(72*i,72*i-15,s)
    lathe("Wheel",rim,[(.058,.02),(.058,.056),(.050,.064),(.028,.066),(.026,.058),(0,.058)],24,Rm(-90*s,'X'))
    for i in range(5): a=2*pi*i/5+.63; cyl("Wheel",chrome,(.042*math.cos(a),s*.066,.042*math.sin(a)),.005,.010,6,axis='Y')
lathe("Wheel",steel,[(.09,-.013),(.185,-.013),(.185,.013),(.09,.013),(.09,-.013)],48,Rm(90,'X')); cyl("Wheel",dark,(0,0,0),.095,.05,32,axis='Y')
for a in range(24):
    for rr in(.12,.155): q=2*pi*a/24+rr*9; cyl("Wheel",blk,(rr*math.cos(q),0,rr*math.sin(q)),.005,.028,6,axis='Y')
for x,r in WX:   # brake calipers stay still while the wheel turns
    for sd in(-1,1):
        for q in(-14,0,14): boxm("CarTrim",cal,(.05,.040,.054),T((x,sd*.885,r))@Rm(q+(180 if x>0 else 0),'Y')@T((.172,0,0)),.010,2)
cam=[((5.4,-3.9,1.15),(.25,0,.50),45,(1300,800)),((-5.0,-3.7,1.75),(-.25,0,.52),45,(1300,800)),((.2,-6.2,.95),(0,0,.58),50,(1300,620))]
L=[((0,0,5),(0,0,0),5,700,(255,255,255)),((4,-5,2),(0,0,.5),1.5,420,(190,212,255)),((-5,-3,2),(0,0,.5),1.5,420,(255,206,170)),((0,-7,3),(0,0,.5),4,260,(255,255,255))]; W0=.35; GR=6

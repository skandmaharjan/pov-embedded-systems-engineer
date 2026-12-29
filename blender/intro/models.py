# Intro models. blender -b --factory-startup -P models.py -- <rocket|car|drone|arm|tunnel> <shot|bake>     1 unit = 1 metre
import sys,os; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(HERE,"..","blender"))
from lib import *; import lib,bake,random
import bmesh
WHAT,MODE=sys.argv[sys.argv.index("--")+1:][:2]; FAST="fast" in sys.argv; OUT=HERE+"/"; reset(); random.seed(4); pi=math.pi
T=Matrix.Translation
def Rm(a,ax): return Matrix.Rotation(math.radians(a),4,ax)
def lathe(g,m,prof,n=48,mx=None):
    bm=bmesh.new(); vs=[[bm.verts.new((r*math.cos(2*pi*i/n),r*math.sin(2*pi*i/n),z)) for i in range(n)] if r>1e-6 else [bm.verts.new((0,0,z))] for r,z in prof]
    for a,b in zip(vs,vs[1:]):
        for i in range(n):
            j=(i+1)%n
            if len(a)==1 and len(b)>1: bm.faces.new((a[0],b[j],b[i])[::-1])
            elif len(b)==1 and len(a)>1: bm.faces.new((a[i],a[j],b[0]))
            elif len(a)>1: bm.faces.new((a[i],a[j],b[j],b[i]))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces); return add(g,m,bm,mx)
def bar(g,m,a,b,r,n=8):
    a,b=Vector(a),Vector(b); d=b-a; bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r,depth=d.length)
    return add(g,m,bm,T((a+b)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4())
def boxm(g,m,s,mx,bev=0,seg=2):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=s,verts=bm.verts)
    if bev: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bev,segments=seg,affect='EDGES',profile=.5)
    return add(g,m,bm,mx)
GR=1.0   # grunge size
def surface(m):
    nt=m.node_tree; b=nt.nodes["Principled BSDF"]; N=nt.nodes.new; L=nt.links.new; pos=N("ShaderNodeNewGeometry").outputs["Position"]
    def noise(s,d=5,st=(1,1,1),r=.6):
        v=N("ShaderNodeVectorMath"); v.operation='MULTIPLY'; L(pos,v.inputs[0]); v.inputs[1].default_value=st; t=N("ShaderNodeTexNoise"); t.inputs["Scale"].default_value=s*GR; t.inputs["Detail"].default_value=d; t.inputs["Roughness"].default_value=r; L(v.outputs[0],t.inputs["Vector"]); return t.outputs[0]
    def ramp(x,a,c,lo,hi):
        t=N("ShaderNodeMapRange"); [setattr(t.inputs[i],'default_value',v) for i,v in((1,a),(2,c),(3,lo),(4,hi))]; L(x,t.inputs[0]); return t.outputs[0]
    def mix(f,a,c,mode='MIX'):
        t=N("ShaderNodeMix"); t.data_type='RGBA'; t.blend_type=mode
        for s,v in((t.inputs[0],f),(t.inputs[6],a),(t.inputs[7],c)):
            if isinstance(v,(int,float,tuple)): s.default_value=v
            else: L(v,s)
        return t.outputs[2]
    c0=tuple(b.inputs["Base Color"].default_value); r0=b.inputs["Roughness"].default_value; m0=b.inputs["Metallic"].default_value; n=m.name; k=lambda q:tuple(v*q for v in c0[:3])+(1,)
    dirty={"CarGloss":.02,"Rim":.05,"RimLip":.03,"Chrome":.03,"Caliper":.05,"RocketWhite":.8,"Concrete":1,"TowerRed":1,"ArmPaint":.55,"Road":1,"CarPaint":0,"CarGlass":.02}.get(n,.35)
    col=mix(ramp(noise(.9),.35,.7,0,1),k(1-.22*dirty),k(1.04 if dirty else 1)); streak=ramp(noise(2.2,6,(1,1,.06)),.5,.78,0,.55*dirty); col=mix(streak,col,k(.42)); col=mix(ramp(noise(9,4),.55,.75,0,.3*dirty),col,k(.62))
    rough=ramp(noise(3,6),.3,.75,max(r0-.06,.05),min(r0+.14*(.4+dirty),1)) if dirty else ramp(noise(3,6),.3,.75,r0,r0+.02); h=noise(22,4)
    ao=N("ShaderNodeAmbientOcclusion"); ao.samples=16; ao.inputs["Distance"].default_value=.5/GR; col=mix(1.0,col,mix(ramp(ao.outputs[1],.1,1,0,1),(.22,.22,.25,1),(1,1,1,1)),'MULTIPLY')
    bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=.25 if n in("Concrete","Road") else .03; bu.inputs["Distance"].default_value=.02/GR; L(h,bu.inputs["Height"]); L(bu.outputs[0],b.inputs["Normal"])
    orm=N("ShaderNodeCombineColor"); L(rough,orm.inputs[1]); orm.inputs[2].default_value=m0
    e1=N("ShaderNodeEmission"); L(col,e1.inputs[0]); e2=N("ShaderNodeEmission"); L(orm.outputs[0],e2.inputs[0]); out=[x for x in nt.nodes if x.type=='OUTPUT_MATERIAL'][0]
    if MODE=="shot": L(col,b.inputs["Base Color"]); L(rough,b.inputs["Roughness"])
    return dict(nt=nt,out=out.inputs[0],color=e1.outputs[0],orm=e2.outputs[0],bsdf=b.outputs[0])
bake.surface=surface
blk=mat("Black",(24,25,28),0,.45); steel=mat("Steel",(176,180,186),1,.32); dark=mat("DarkMetal",(70,72,78),1,.4); rubber=mat("Rubber",(20,20,22),0,.85)
FL=[]; cam=[]
def glow(name,rgb,e): FL.append(name); return mat(name+"_g",rgb,0,.4,e)
if WHAT=="rocket":
    wh=mat("RocketWhite",(226,228,230),0,.38); blu=mat("RocketBlue",(24,62,140),0,.4); con=mat("Concrete",(128,126,122),0,.9); red=mat("TowerRed",(150,44,34),0,.6); noz=mat("Nozzle",(92,84,80),1,.35)
    R=1.85; B=5.2   # body starts B above the ground
    lathe("RocketBody",wh,[(R*.97,B),(R,B+.25),(R,B+13.6),(R*1.006,B+13.62),(R*1.006,B+13.8),(R,B+13.82),(R,B+24)],64)
    lathe("RocketBody",blk,[(R*1.004,B+24),(R*1.004,B+27.4)],64); lathe("RocketTop",wh,[(R,B+27.4),(R,B+34.6),(R*1.02,B+34.7),(R*1.32,B+35.9)],64)
    og=[(2.45*(1-(t/8.6)**2.1)**.62 if t<8.6 else 0,B+41+t) for t in [i*8.6/22 for i in range(23)]]
    lathe("RocketTop",wh,[(2.44,B+35.9),(2.45,B+36.0)]+[(2.45,B+38.4),(2.46,B+38.42),(2.46,B+38.5),(2.45,B+38.52)]+og,64)
    for z in (B+3.4,B+7.6,B+11,B+17.2,B+20.6,B+30.2): lathe("RocketBody" if z<B+27 else "RocketTop",blk,[(R*1.0008,z),(R*1.003,z+.015),(R*1.003,z+.05),(R*1.0008,z+.065)],64)
    lathe("RocketBody",blu,[(R*1.0025,B+21.2),(R*1.0025,B+22.6)],64); lathe("RocketTop",blu,[(2.456,B+39.2),(2.456,B+40.4)],64)
    for a in (0,180): bar("RocketBody",wh,(math.cos(math.radians(a+45))*(R+.06),math.sin(math.radians(a+45))*(R+.06),B+.4),(math.cos(math.radians(a+45))*(R+.06),math.sin(math.radians(a+45))*(R+.06),B+26),.14,8)
    bm=None
    for i,ch in enumerate("VOLT-1"):   # name down the side, wrapped onto the body
        for a in (-90,):
            q=math.radians(a); text("RocketBody",blk,ch,(0,0,0),1.75,ext=.02,R=T((0,0,0))) ; o=lib.G[("RocketBody","Black")][-1]
            for v in o.data.vertices:
                x,y,z=v.co; th=q+x/R; rr=R+.012+z*.3; v.co=(rr*math.cos(th),rr*math.sin(th),B+19.4-i*1.65+y)
    for i in range(4):
        q=Rm(45+90*i,'Z'); poly("RocketBody",wh,[(R-.05,B-.4),(R+1.5,B-1.5),(R+1.5,B-.3),(R+.5,B+3),(R-.05,B+4.2)],-.07,.07,.03,q@Rm(90,'X'))
        boxm("RocketBody",blk,(.12,1.2,1.5),q@T((R+.12,0,B+25.4)),.03)
    bell=[(.2,0),(.24,-.18),(.2,-.4),(.27,-.62),(.4,-.95),(.52,-1.4),(.56,-1.65),(.53,-1.65),(.38,-.98),(.18,-.42)]
    for x,y in [(0,0)]+[(1.22*math.cos(i*pi/4),1.22*math.sin(i*pi/4)) for i in range(8)]: lathe("RocketEngines",noz,[(r,z+B) for r,z in bell],24,T((x,y,0)))
    cyl("RocketEngines",dark,(0,0,B+.02),R*.96,.2,48)
    # pad
    for a in range(0,360,90): boxm("Pad",con,(9,4.6,3.4),Rm(a+45,'Z')@T((8.6,0,1.7)),.15); boxm("Pad",dark,(2.2,.7,.7),Rm(a+45,'Z')@T((3.6,0,3.5)),.06); bar("Pad",steel,Rm(a+45,'Z')@Vector((4.5,0,3.5)),Rm(a+45,'Z')@Vector((2.2,0,5.0)),.16)
    box("Pad",con,(0,0,.05),(46,46,.5),.1); lathe("Pad",dark,[(3.2,.32),(3.2,3.3),(3.6,3.3),(3.6,.32)],32)
    for i in range(46): a=random.random()*6.28; r=random.uniform(10,21); boxm("Pad",dark if i%3 else blk,(random.uniform(.4,1.8),random.uniform(.4,1.4),random.uniform(.3,1.5)),T((r*math.cos(a),r*math.sin(a),.6)),.04) if abs(math.cos(a))<.8 else None
    # tower
    X,W,H=-9.5,2.1,52
    for sx in(-1,1):
        for sy in(-1,1): boxm("Tower",red,(.38,.38,H),T((X+sx*W,sy*W,H/2)),.03,1)
    for i in range(16):
        z=1.2+i*3.2
        for s in(-1,1): boxm("Tower",red,(2*W,.2,.2),T((X,s*W,z)),0); boxm("Tower",red,(.2,2*W,.2),T((X+s*W,0,z)),0); bar("Tower",red,(X-W,s*W,z),(X+W,s*W,z+3.2),.08,6); bar("Tower",red,(X+s*W,-W,z),(X+s*W,W,z+3.2),.08,6)
        boxm("Tower",dark,(2*W,2*W,.06),T((X,0,z+.1)),0); boxm("Tower",dark,(1.3,1.3,2.6),T((X,0,z+1.6)),.03,1)
    for z,l in((19,5.3),(33,5.3),(44.5,4.7)):
        for s in(-.7,.7): boxm("Tower",red,(l,.18,.18),T((X+W+l/2,s,z)),0); boxm("Tower",red,(l,.18,.18),T((X+W+l/2,s,z+1.5)),0)
        for i in range(5): bar("Tower",red,(X+W+i*l/5,.7,z),(X+W+(i+1)*l/5,.7,z+1.5),.05,6); bar("Tower",red,(X+W+i*l/5,-.7,z),(X+W+(i+1)*l/5,-.7,z+1.5),.05,6)
        boxm("Tower",dark,(l,1.3,.06),T((X+W+l/2,0,z+.1)),0); tube("Tower",blk,[(X+W,.4,z+.9),(X+W+l*.5,.4,z+.1),(X+W+l,.4,z+.9)],.09,8,6)
    bar("Tower",red,(X,0,H),(X,0,H+9),.09); 
    fg=glow("Beacons",(255,60,40),14)
    for p in((X,0,H+9.1),(X+W,W,H+.2),(X-W,-W,H+.2)): boxm("Beacons",fg,(.35,.35,.35),T(p),.08)
    lg=glow("TowerLamps",(255,226,180),10)
    for i in range(1,16,2): boxm("TowerLamps",lg,(.5,.12,.22),T((X+.6,-W-.15,1.2+i*3.2+2.6)),0); boxm("TowerLamps",lg,(.12,.5,.22),T((X+W+.15,.9,1.2+i*3.2+2.6)),0)
    for i,(x,y) in enumerate(((19,-19),(-20,-18),(19,19),(-20,19))):
        bar("Pad",steel,(x,y,0),(x,y,17),.2); q=T((x,y,17.4))@Matrix.Rotation(math.atan2(-y,-x),4,'Z')@Rm(-14 if 0 else 14,'Y'); boxm("Pad",blk,(.3,3.4,1.9),q,.05); fl=glow("Floods",(235,242,255),22) if i==0 else fl
        for a in(-1.1,0,1.1):
            for c in(-.45,.45): boxm("Floods",fl,(.06,.85,.66),q@T((.18,a,c)),.02)
    cam=[((34,-46,3.2),(-2,0,23),26,(900,1200)),((9,-13,2.2),(0,0,5.6),32,(1200,800))]; L=[((30,-30,20),(0,0,20),12,26000,(255,236,210)),((-30,-20,30),(0,0,25),14,17000,(150,185,255))]; W0=.15
elif WHAT=="car":
    exec(compile(open(HERE+"/car.py").read(),"car.py","exec"))
elif WHAT=="drone":
    sh=mat("DroneShell",(52,55,62),.2,.32); gr=mat("DroneGrey",(168,172,180),0,.4); org=mat("DroneOrange",(236,110,30),0,.4); lens=mat("Lens",(6,8,16),0,.04)
    def blob(g,m,pr,mx,lv=2):
        bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.bevel(bm,geom=bm.edges[:],offset=.2,segments=2,affect='EDGES'); 
        for v in bm.verts: v.co=pr(v.co)
        o=add(g,m,bm,mx); s=o.modifiers.new("s","SUBSURF"); s.levels=lv; bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier="s"); return o
    blob("DroneBody",sh,lambda c:Vector((c.x*.36,c.y*.15*(1-.35*max(0,c.x)),c.z*.105*(1-.5*max(0,c.x*1.2)))),T((0,0,0)))
    blob("DroneBody",gr,lambda c:Vector((c.x*.22,c.y*.105,c.z*.05)),T((-.04,0,.045)))
    for sd in(-1,1): boxm("DroneBody",org,(.16,.004,.010),T((-.02,sd*.0745,.012)),.001); boxm("DroneBody",blk,(.05,.012,.03),T((.10,sd*.055,.0)),.004)
    for i in range(6): box("DroneBody",blk,(-.115+i*.012,0,.0705),(.005,.07,.004),0)
    MOT=[]
    for sx in(-1,1):
        for sy in(-1,1):
            p=Vector((sx*.20+.0,sy*.235,.045)); MOT.append(p); tube("DroneBody",sh,[(sx*.10,sy*.05,.005),(sx*.15,sy*.13,.03),(p.x,p.y,.028)],.0155,12,8); lathe("DroneBody",gr,[(.0,-.03),(.021,-.028),(.0235,-.015),(.0235,.012),(.020,.018),(0,.019)],28,T(p)); lathe("DroneBody",blk,[(.0238,-.004),(.0240,0),(.0238,.004)],28,T(p)); bar("DroneBody",sh,(p.x,p.y,.01),(p.x+sx*.012,p.y,-.085),.0065); boxm("DroneBody",rubber,(.03,.014,.008),T((p.x+sx*.012,p.y,-.088)),.003)
    # propeller, one, at origin
    for a in(0,180):
        bm=bmesh.new(); rows=[]
        for i in range(15):
            t=i/14; r=.012+t*.118; c=.0135*(1+.9*math.sin(min(t*1.6,1)*pi/2)-1.15*t**3); tw=math.radians(26-18*t); rows.append([bm.verts.new((r,-.25*c*2*math.cos(tw)-.004*t,.5*c*math.sin(tw))),bm.verts.new((r,.1*c,.003)),bm.verts.new((r,.75*c*2*math.cos(tw)*.75,-1.0*c*math.sin(tw)))])
        for q,w in zip(rows,rows[1:]):
            for j in(0,1): bm.faces.new((q[j],w[j],w[j+1],q[j+1]))
        bmesh.ops.solidify(bm,geom=bm.faces[:],thickness=.0018); add("Prop",blk,bm,Rm(a,'Z'))
    cyl("Prop",gr,(0,0,.001),.0125,.012,20,bev=.003)
    # camera on a gimbal
    boxm("DroneCam",gr,(.012,.075,.02),T((.135,0,-.035)),.004); boxm("DroneCam",gr,(.014,.008,.05),T((.145,.036,-.055)),.003); boxm("DroneCam",sh,(.052,.056,.048),T((.158,0,-.062)),.010,3)
    lathe("DroneCam",blk,[(.0205,0),(.0205,.014),(.0185,.0155),(.016,.011),(.0,.011)],32,T((.184,0,-.062))@Rm(90,'Y')); lathe("DroneCam",lens,[(.0158,.0112),(.012,.0135),(.006,.0146),(0,.015)],28,T((.184,0,-.062))@Rm(90,'Y'))
    lg=glow("DroneLedR",(255,40,30),16); gg=glow("DroneLedG",(60,255,110),16)
    for sy in(-1,1): boxm("DroneLedR",lg,(.018,.010,.005),T((.20,sy*.235,.012)),.002); boxm("DroneLedG",gg,(.018,.010,.005),T((-.20,sy*.235,.012)),.002)
    cam=[((.62,-.55,.22),(0,0,0),45,(1300,800))]; L=[((1,-1,1.5),(0,0,0),.8,22,(255,235,210)),((-1,1,.8),(0,0,0),.6,24,(150,190,255))]; W0=.5; GR=30
elif WHAT=="arm":
    pa=mat("ArmPaint",(232,112,24),0,.35); con=mat("Concrete",(96,98,102),0,.85)
    # every piece is modelled at its joint: origin = pivot. Arm stands along +z, reach along +x
    lathe("ArmBase",dark,[(.0,0),(.46,0),(.46,.06),(.40,.09),(.36,.12),(.34,.34),(.30,.40),(0,.40)],48)
    for i in range(8): cyl("ArmBase",steel,(.42*math.cos(i*pi/4+.2),.42*math.sin(i*pi/4+.2),.075),.022,.04,6)
    box("ArmBase",blk,(-.42,0,.17),(.20,.24,.2),.02)
    lathe("ArmTurn",pa,[(0,0),(.31,0),(.33,.03),(.33,.22),(.28,.30),(0,.30)],48); boxm("ArmTurn",pa,(.42,.16,.52),T((.12,.17,.36)),.06,3); boxm("ArmTurn",pa,(.42,.16,.52),T((.12,-.17,.36)),.06,3); cyl("ArmTurn",blk,(-.18,0,.40),.11,.30,32,bev=.02); cyl("ArmTurn",dark,(.15,.27,.45),.15,.10,40,axis='Y',bev=0); cyl("ArmTurn",blk,(.15,.38,.45),.09,.16,32,axis='Y',bev=0); tube("ArmTurn",blk,[(-.25,.1,.05),(-.34,.16,.3),(-.12,.24,.52)],.03,10,8)
    def limb(g,L_,w0,w1,d0,d1):
        bm=bmesh.new(); rows=[]
        for t in(0,.12,.3,.7,.88,1):
            w=w0+(w1-w0)*t; d=d0+(d1-d0)*t; k=.86 if .2<t<.8 else 1; c=.32; pts=[]
            for sx,sy in((1,1),(-1,1),(-1,-1),(1,-1)):
                a=[(sx*w*k,sy*d*(1-c)),(sx*w*k*(1-c),sy*d)]; pts+=a if sx*sy>0 else a[::-1]
            rows.append([bm.verts.new((x,y,t*L_)) for x,y in pts])
        for a,b in zip(rows,rows[1:]):
            for i in range(8): bm.faces.new((a[i],a[(i+1)%8],b[(i+1)%8],b[i]))
        bm.faces.new(rows[0]); bm.faces.new(rows[-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); o=add(g,pa,bm); q=o.modifiers.new("b","BEVEL"); q.width=.018; q.segments=3; q.limit_method='ANGLE'; bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_apply(modifier="b")
    limb("ArmUpper",1.15,.17,.13,.085,.08); cyl("ArmUpper",pa,(0,0,0),.19,.18,48,axis='Y'); cyl("ArmUpper",pa,(0,0,1.15),.155,.17,48,axis='Y')
    for z,r in((0,.12),(1.15,.10)):
        for s in(-1,1): cyl("ArmUpper",dark,(0,s*.095,z),r,.02,36,axis='Y'); [cyl("ArmUpper",steel,(r*.75*math.cos(i*pi/3),s*.106,z+r*.75*math.sin(i*pi/3)),.011,.01,6,axis='Y') for i in range(6)]
    tube("ArmUpper",blk,[(-.18,.02,.05),(-.23,.05,.55),(-.16,.05,1.1)],.028,10,10)
    boxm("ArmFore",pa,(.34,.30,.30),T((.02,.0,.04)),.06,3); cyl("ArmFore",blk,(-.20,.07,.07),.062,.16,28,axis='X'); cyl("ArmFore",blk,(-.20,-.07,.07),.062,.16,28,axis='X'); lathe("ArmFore",pa,[(.125,.16),(.12,.22),(.088,.95),(.095,.98),(.095,1.04),(0,1.04)],40,Rm(90,'Y')); lathe("ArmFore",dark,[(.126,.17),(.128,.18),(.126,.20)],40,Rm(90,'Y')); tube("ArmFore",blk,[(-.05,0,.20),(.4,0,.19),(.9,.02,.12)],.022,10,10); boxm("ArmFore",blk,(.16,.012,.05),T((.55,-.108,0)),.003)
    boxm("ArmWrist",pa,(.10,.05,.13),T((.03,.062,0)),.02,3); boxm("ArmWrist",pa,(.10,.05,.13),T((.03,-.062,0)),.02,3); cyl("ArmWrist",dark,(.06,0,0),.055,.17,32,axis='Y'); lathe("ArmWrist",steel,[(.05,.06),(.05,.15),(.062,.155),(.062,.17),(0,.17)],32,Rm(90,'Y'))
    lathe("ArmWrist",blk,[(.03,.17),(.03,.26),(.022,.28),(.022,.34)],24,Rm(90,'Y')); tube("ArmWrist",steel,[(.34,0,0),(.42,0,-.004),(.48,0,-.06),(.505,0,-.12)],.014,12,8); lathe("ArmWrist",mat("Copper",(190,110,60),1,.3),[(.016,0),(.016,.04),(.008,.07),(.0,.07)],20,T((.505,0,-.115))@Rm(168,'Y'))
    # work piece: a metal frame on a fixture
    for y in(-.42,.42): boxm("WorkPiece",steel,(1.5,.09,.09),T((0,y,.80)),.012)
    for x in(-.7,-.2,.3,.7): boxm("WorkPiece",steel,(.07,.84,.07),T((x,0,.80)),.01)
    boxm("WorkPiece",steel,(.9,.7,.012),T((.1,0,.852)),.003)
    for x in(-.6,.6):
        for y in(-.42,.42): boxm("WorkPiece",dark,(.10,.10,.74),T((x,y,.37)),.01); boxm("WorkPiece",dark,(.22,.22,.03),T((x,y,.015)),.004); boxm("WorkPiece",mat("Clamp",(214,170,20),0,.4),(.05,.05,.16),T((x+.09,y,.87)),.008)
    POSE=[("ArmTurn",T((0,0,.40))),("ArmUpper",T((0,0,.40))@T((.15,0,.45))@Rm(12,'Y')),("ArmFore",T((0,0,.40))@T((.15,0,.45))@Rm(12,'Y')@T((0,0,1.15))@Rm(12,'Y')),("ArmWrist",T((0,0,.40))@T((.15,0,.45))@Rm(12,'Y')@T((0,0,1.15))@Rm(12,'Y')@T((1.07,0,0))@Rm(20,'Y')),("WorkPiece",T((1.75,0,0)))]
    cam=[((3.6,-3.4,1.7),(.8,0,.95),40,(1300,800))]; L=[((3,-3,4),(.5,0,1),1.5,500,(255,240,220)),((-2,3,3),(.5,0,1),1.5,400,(140,180,255))]; W0=.25; GR=4
elif WHAT in("truck","bird","station","earth"):
    exec(compile(open(HERE+"/extra.py").read(),"extra.py","exec"))
elif WHAT=="tunnel":
    con=mat("Concrete",(118,116,114),0,.85); road=mat("Road",(40,41,44),0,.55); tile=mat("Tile",(176,180,182),0,.25); yl=mat("Yellow",(210,160,40),0,.6); wl=mat("LineWhite",(210,210,206),0,.6)
    D=8; Wd=5.4
    prof=[(Wd,1.05),(Wd+.12,1.1),(Wd+.12,2.2),(Wd-.15,3.4),(Wd-1.0,4.7),(Wd-2.4,5.5),(0,5.85)]; full=prof+[(-x,z) for x,z in prof[-2::-1]]
    bm=bmesh.new(); r=[[bm.verts.new((y,x,z)) for x,z in full] for y in(-D/2,D/2)]
    for i in range(len(full)-1): bm.faces.new((r[0][i],r[0][i+1],r[1][i+1],r[1][i]))
    add("TunnelWall",con,bm)
    for s in(-1,1):
        box("TunnelWall",con,(0,s*(Wd+.05),.5),(D,.5,1.1),.0); box("TunnelWall",yl,(0,s*(Wd-.21),1.0),(D,.02,.10),0); box("TunnelWall",con,(0,s*(Wd-.55),.12),(D,.9,.24),.0)
        for i in range(8): box("TunnelWall",tile,(-D/2+.5+i,s*(Wd+.09),1.66),(.97,.05,1.0),.008,1)
        tube("TunnelWall",blk,[(-D/2,s*(Wd-.35),3.75),(0,s*(Wd-.35),3.75),(D/2,s*(Wd-.35),3.75)],.06,8,1); tube("TunnelWall",steel,[(-D/2,s*(Wd-.28),3.45),(0,s*(Wd-.28),3.45),(D/2,s*(Wd-.28),3.45)],.09,8,1)
        for x in(-D/2+.4,D/2-.4): boxm("TunnelWall",dark,(.12,.12,.7),T((x,s*(Wd-.22),3.6)),0)
    for i in range(24): a,b=full[max(0,min(len(full)-2,int(i/24*(len(full)-1))))],0
    for x in(-D/2+.06,): 
        for (a,b),(c,d) in zip(full,full[1:]): bar("TunnelWall",dark,(x,a*.985,b*.99),(x,c*.985,d*.99),.05,6)
    box("TunnelRoad",road,(0,0,-.05),(D,9.9,.1),0)
    for y in(-4.35,4.35): box("TunnelRoad",wl,(0,y,.003),(D,.14,.006),0)
    for y in(-1.45,1.45): box("TunnelRoad",wl,(0,y,.003),(3.2,.13,.006),0)
    lg=glow("TunnelLamps",(255,232,200),9)
    for y in(-2.6,2.6): box("TunnelLamps",lg,(0,y,5.18),(3.4,.22,.06),0); box("TunnelWall",blk,(0,y,5.26),(3.6,.36,.12),.01)
    cam=[((-9,-1.2,1.6),(4,0,1.7),24,(1200,800))]; L=[((0,0,5),(0,0,0),3,300,(255,235,205))]; W0=.12; GR=1.2
bake.FLAT|=set(FL); bake.SIZE.update(dict(RocketBody=2048,RocketTop=1024,RocketEngines=1024,Tower=1024,Pad=2048,CarBody=2048,CarGlass=512,CarTrim=1024,Wheel=1024,DroneBody=2048,Prop=512,DroneCam=1024,ArmBase=1024,ArmTurn=1024,ArmUpper=1024,ArmFore=1024,ArmWrist=1024,WorkPiece=1024,TunnelWall=2048,TunnelRoad=1024))
for obs_ in lib.G.values():   # cutting shapes can leave an empty material slot
    for o in obs_:
        ms_=[m for m in o.data.materials]
        if None in ms_:
            k=[m for m in ms_ if m][0]
            for p in o.data.polygons: p.material_index=0
            o.data.materials.clear(); o.data.materials.append(k)
for ms in {m.name:m for obs in lib.G.values() for o in obs for m in o.data.materials}.values():
    if MODE=="shot" and not ms.name.endswith("_g"): surface(ms)
if WHAT=="tunnel": lib.G=dict(lib.G)
obs=bake.join(1,40)
if MODE=="shot":
    if WHAT=="arm":
        for n,mx in POSE: bpy.data.objects[n].matrix_world=mx
    if WHAT=="car":
        w=bpy.data.objects["Wheel"]
        for x,r in WX:
            for sd in(-1,1): o=bpy.data.objects.new("w",w.data); bpy.context.collection.objects.link(o); o.location=(x,sd*.85,r); o.scale=(r/.35,)*3
        w.hide_render=True
    if WHAT=="drone":
        p=bpy.data.objects["Prop"]
        for i,q in enumerate(MOT): o=bpy.data.objects.new("p",p.data); bpy.context.collection.objects.link(o); o.location=q+Vector((0,0,.022)); o.rotation_euler=(0,0,i*.7)
        p.hide_render=True
    if WHAT=="truck":
        for n,x,y in WHEELS:
            for sd in(-1,1): o=bpy.data.objects.new("w",bpy.data.objects[n].data); bpy.context.collection.objects.link(o); o.location=(x,sd*y,.52)
        for n in("TruckWheel","TruckDual"): bpy.data.objects[n].hide_render=True
    if WHAT=="bird":
        for n,p in ST: bpy.data.objects[n].location=p
    if WHAT not in("tunnel","bird","station","earth"): box("Gnd",mat("gnd",(46,48,52),0,.35),(0,0,-.03 if WHAT!="drone" else -5),(300,300,.05))
    bake.gpu(); world(W0,(70,95,150))
    for l in L: area(*l[:3],l[3],l[4])
    for i,(a,b,ln,res) in enumerate(cam): shot(OUT+f"shot_{WHAT}{i}.png",a,b,ln,tuple(v//2 for v in res) if FAST else res,12 if FAST else 40)
else:
    bake.bake_all(obs,OUT+"baked"); bake.export(OUT+WHAT+".glb",obs)
print("DONE",WHAT)

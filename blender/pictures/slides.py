# Slideshow pictures. blender -b --factory-startup -P slides.py -- <station|robots|rocket|car|drone> <test|final>     1 unit = 1 metre
import sys,os,math,random; HERE=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.join(HERE,"..",".."); sys.path.insert(0,os.path.join(ROOT,"blender"))
from lib import *; import lib,bake
WHAT,MODE=sys.argv[sys.argv.index("--")+1:][:2]; FINAL=MODE=="final"; reset(); random.seed(7); S=bpy.context.scene; pi=math.pi; T=Matrix.Translation; bake.gpu()
def R(a,x): return Matrix.Rotation(math.radians(a),4,x)
def Sc(k): return Matrix.Scale(k,4)
def load(n):
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT,"intro",n+".glb")); d={}
    for o in list(bpy.context.selected_objects): d[o.name.split(".")[0]]=o; o.rotation_mode='QUATERNION'
    return d
def put(o,mx,copy=True):
    if copy: q=o.copy(); S.collection.objects.link(q)
    else: q=o
    q.matrix_world=mx; return q
def hide(d):
    for o in d.values(): o.hide_render=True
def show(d,names,mx):
    r=[]
    for n in names: q=put(d[n],mx); q.hide_render=False; r.append(q)
    return r
def bsdf(o): return [next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED') for m in o.data.materials]
def emit(n,rgb,e): m=mat(n,rgb,emit=e); return m
def lamp(kind,loc,e,rgb,size=.2,to=None,**k):
    l=bpy.data.lights.new("l",kind); l.energy=e; l.color=lin(rgb)[:3]
    if kind=="SUN": l.angle=size
    elif kind=="AREA": l.size=size
    else: l.shadow_soft_size=size
    for a,b in k.items(): setattr(l,a,b)
    o=bpy.data.objects.new("l",l); S.collection.objects.link(o); o.location=loc
    if to is not None: o.rotation_euler=(Vector(to)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
    return o
def camera(loc,to,lens,roll=0,fstop=0,focus=None):
    c=bpy.data.cameras.new("c"); c.lens=lens; c.clip_start=.02; c.clip_end=20000; o=bpy.data.objects.new("c",c); S.collection.objects.link(o); S.camera=o
    o.matrix_world=T(loc)@(Vector(to)-Vector(loc)).to_track_quat('-Z','Y').to_matrix().to_4x4()@R(roll,'Z')
    if fstop: c.dof.use_dof=True; c.dof.focus_distance=(Vector(focus or to)-Vector(loc)).length; c.dof.aperture_fstop=fstop
    return o
class NT:
    def __init__(s,nt): s.t=nt; s.N=nt.nodes.new; s.L=nt.links.new
    def n(s,typ,ins={},**k):
        o=s.N("ShaderNode"+typ)
        for a,b in k.items(): setattr(o,a,b)
        for i,v in ins.items():
            if hasattr(v,'node'): s.L(v,o.inputs[i])
            else: o.inputs[i].default_value=v
        return o
    def m(s,op,a,b=0,c=0): return s.n("Math",{0:a,1:b,2:c},operation=op).outputs[0]
    def rng(s,x,a,b,lo=0,hi=1): return s.n("MapRange",{0:x,1:a,2:b,3:lo,4:hi}).outputs[0]
    def ramp(s,x,*st):
        c=s.N("ShaderNodeValToRGB"); e=c.color_ramp.elements
        while len(e)<len(st): e.new(.5)
        for q,(p,cl) in zip(e,st): q.position=p; q.color=tuple(cl)+(1,)
        s.L(x,c.inputs[0]); return c.outputs[0]
    def mix(s,f,a,b,mode='MIX'):
        t=s.n("Mix",data_type='RGBA',blend_type=mode)
        for i,v in((0,f),(6,a),(7,b)):
            if hasattr(v,'node'): s.L(v,t.inputs[i])
            else: t.inputs[i].default_value=v
        return t.outputs[2]
def sky(stops,sun=None,suns=(),stars=0,power=1.0,light=None):   # stops: (height -1..1 -> 0..1, linear rgb)
    w=bpy.data.worlds.new("w"); S.world=w; w.use_nodes=True; t=NT(w.node_tree); d=t.n("TexCoord").outputs["Generated"]; z=t.n("SeparateXYZ",{0:d}).outputs[2]
    c=t.ramp(t.m('MULTIPLY_ADD',z,.5,.5),*stops)
    if sun:
        v=Vector(sun).normalized(); dt=t.n("VectorMath",{0:d,1:v},operation='DOT_PRODUCT').outputs["Value"]
        for p,k,rgb in suns: g=t.m('MULTIPLY',t.m('POWER',t.m('MAXIMUM',dt,0),p),k); c=t.mix(1.0,c,t.mix(g,(0,0,0,1),tuple(rgb)+(1,)),'ADD')
    if stars:
        for sc,th in((230,.06),(90,.032)):
            vo=t.n("TexVoronoi",{"Vector":d,"Scale":sc}); s1=t.rng(vo.outputs["Distance"],th,th*.3); b=t.n("SeparateColor",{0:vo.outputs["Color"]}).outputs[0]; q=t.m('MULTIPLY',t.m('MULTIPLY',s1,t.m('POWER',b,4)),t.rng(z,-.02,.25)if stars<0 else 1.0); c=t.mix(1.0,c,t.n("VectorMath",{0:(1,1,1),"Scale":t.m('MULTIPLY',q,abs(stars))},operation='SCALE').outputs[0],'ADD')
    bg=next(n for n in w.node_tree.nodes if n.type=='BACKGROUND'); t.L(c,bg.inputs[0]); bg.inputs[1].default_value=power
def newmat(n):
    m=bpy.data.materials.new(n); m.use_nodes=True; t=NT(m.node_tree); return m,t,next(x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED'),next(x for x in m.node_tree.nodes if x.type=='OUTPUT_MATERIAL')
def spin(o,axis,rate,base=0):
    o.rotation_mode='XYZ'; f=o.driver_add("rotation_euler",axis).driver; f.type='SCRIPTED'; f.expression=f"{base}+frame*{rate}"
EXPO=0.0; SAMP=320; VS=0
if WHAT=="station":
    st=load("station"); rk=load("rocket"); [setattr(o,'hide_render',o.name!="RocketTop") for o in rk.values()]
    sky([(0,(0,0,.002)),(1,(.001,.002,.006))],stars=9)
    # the planet, drawn by maths so it stays sharp
    m,t,b,out=newmat("earth"); pos=t.n("TexCoord").outputs["Object"]
    def nz(s,d=12,o=0,dist=0,st_=(1,1,1),r=.62): return t.n("TexNoise",{"Vector":t.n("VectorMath",{0:pos,1:st_,2:(o,o,o)},operation='MULTIPLY_ADD').outputs[0],"Scale":s,"Detail":d,"Roughness":r,"Distortion":dist}).outputs[0]
    ln=nz(.20,15,31); land=t.rng(ln,.505,.515); sea=t.ramp(ln,(.36,(.003,.016,.075)),(.47,(.006,.05,.15)),(.505,(.02,.17,.24))); soil=t.ramp(nz(.6,14,7),(.38,(.02,.07,.02)),(.5,(.07,.10,.035)),(.62,(.30,.21,.11)))
    cl=t.m('MULTIPLY',t.rng(nz(.42,15,77,1.6,(1,1,1.7)),.50,.70),t.rng(nz(2.6,12,5,.5),.30,.62,.35,1)); base=t.mix(cl,t.mix(land,sea,soil),(.86,.90,.95,1)); base=t.mix(1.0,base,(.50,.52,.58,1),"MULTIPLY"); t.L(base,b.inputs["Base Color"]); t.L(t.mix(t.m('MAXIMUM',cl,land),(.22,)*3+(1,),(.9,)*3+(1,)),b.inputs["Roughness"])
    bu=t.n("Bump",{"Height":cl,"Strength":.5,"Distance":.05}); t.L(bu.outputs[0],b.inputs["Normal"])
    fr=t.n("LayerWeight",{"Blend":.32}).outputs["Facing"]; b.inputs["Emission Color"].default_value=(.10,.40,1,1); t.L(t.m('MULTIPLY',t.m('POWER',fr,4.5),.9),b.inputs["Emission Strength"])
    E=Vector((-150,240,-262))*20; K=27*20
    bpy.ops.mesh.primitive_uv_sphere_add(segments=256,ring_count=128,radius=10); e=bpy.context.object; e.data.materials.append(m); bpy.ops.object.shade_smooth(); e.matrix_world=T(E)@R(35,'X')@R(-20,'Z')@Sc(K)
    # thin glowing air
    m,t,b,out=newmat("air"); g=t.n("NewGeometry"); 
    lw=t.n("LayerWeight",{"Blend":.5}).outputs["Facing"]; k=t.m('POWER',t.rng(lw,1.0,.70),2.6); em=t.n("Emission",{0:(.12,.42,1,1),1:t.m('MULTIPLY',k,5.0)}); ad=t.n("AddShader",{0:em.outputs[0],1:t.n("BsdfTransparent").outputs[0]})
    ms=t.n("MixShader",{0:g.outputs["Backfacing"],1:t.n("BsdfTransparent").outputs[0],2:ad.outputs[0]}); t.L(ms.outputs[0],out.inputs[0])
    q=e.copy(); q.data=e.data.copy(); q.data.materials.clear(); q.data.materials.append(m); S.collection.objects.link(q); q.matrix_world=e.matrix_world@Sc(1.035); q.visible_diffuse=q.visible_shadow=False
    for b in bsdf(st["StationWings"]): b.inputs["Roughness"].default_value=.25 if not b.inputs["Roughness"].links else .25
    # ship: nose points at the docking port
    ship=rk["RocketTop"]; put(ship,T((13.3,-.1,0))@R(-90,'Y')@Sc(.56)@T((0,0,-54.8)),False)
    dk=mat("dk",(22,24,28),.6,.4); fl=emit("thr",(120,190,255),30)
    # docking lamps, the lights that the player codes
    red=emit("red",(255,4,2),.9); red.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value=(.02,0,0,1); wh=mat("wh",(210,212,216),.3,.4)
    for a in(35,145,215,325): p=Vector((8.25,2.12*math.cos(math.radians(a)),2.12*math.sin(math.radians(a)))); cyl("l",dk,p,.30,.34,28,axis='X'); cyl("l",red,p+Vector((.24,0,0)),.24,.22,28,axis='X'); lamp("POINT",p+Vector((1.3,0,0)),330,(255,40,25),.2)
    lamp("SPOT",(9.3,0,0),1500,(255,60,40),.3,(14,0,0),spot_size=1.3,spot_blend=.8)
    lamp("SUN",(0,0,0),5.2,(255,240,220),.009,(-.75,.60,-.55)); lamp("SUN",(0,0,0),.55,(90,150,255),1.2,(.1,-.25,1)); lamp("AREA",(26,-26,4),2600,(190,215,255),14,(6,0,0))
    camera((23.5,-19.5,7.6),(5.6,.6,2.25),30,-4); EXPO=.25
elif WHAT=="robots":
    a=load("arm"); c=load("car"); hide(a); hide(c)
    sky([(0,(.006,.010,.022)),(1,(.012,.022,.05))])
    def arm(mx,turn,up,fo,wr):
        M=mx@T((0,0,.40))@R(turn,'Z'); show(a,["ArmBase"],mx); show(a,["ArmTurn"],M); M=M@T((.15,0,.45))@R(up,'Y'); show(a,["ArmUpper"],M); M=M@T((0,0,1.15))@R(fo,'Y'); show(a,["ArmFore"],M); M=M@T((1.07,0,0))@R(wr,'Y'); show(a,["ArmWrist"],M); return M@Vector((.52,0,-.185))
    tip=arm(Matrix(),0,12,20,20); show(a,["WorkPiece"],T((1.62,0,0))); print("TIP",tip)
    for b in bsdf(a["ArmUpper"])+bsdf(a["ArmFore"])+bsdf(a["ArmTurn"]): b.inputs["Coat Weight"].default_value=.5; b.inputs["Coat Roughness"].default_value=.12
    # shiny factory floor
    m,t,b,out=newmat("floor"); pos=t.n("NewGeometry").outputs["Position"]; n1=t.n("TexNoise",{"Vector":pos,"Scale":.7,"Detail":8.0}).outputs[0]; n2=t.n("TexNoise",{"Vector":pos,"Scale":9.0,"Detail":6.0}).outputs[0]
    t.L(t.mix(n1,(.018,.022,.03,1),(.05,.056,.068,1)),b.inputs["Base Color"]); t.L(t.m('ADD',t.rng(n1,.35,.65,.10,.30),t.m('MULTIPLY',n2,.08)),b.inputs["Roughness"]); t.L(t.n("Bump",{"Height":n2,"Strength":.06,"Distance":.01}).outputs[0],b.inputs["Normal"])
    box("f",m,(0,5,-.05),(60,40,.1)); 
    wall=mat("wall",(62,80,120),.1,.5); dk=mat("dk",(20,23,30),.5,.4); yl=mat("yl",(245,180,20),0,.35); cy=emit("cy",(60,215,255),9); wt=emit("wt",(225,238,255),11); steel=mat("steelx",(150,156,168),1,.28)
    box("yl",yl,(1.6,-1.55,.002),(9,.12,.004)); box("yl",yl,(-2.3,1.2,.002),(.12,5.6,.004))
    box("w",wall,(0,11,4),(60,.3,9))
    for i in range(-10,11): box("w",dk,(i*2.4,10.75,4),(.22,.3,9),.02); box("w",wall,(i*2.4+1.2,10.8,2.6),(1.9,.14,1.6),.04)
    for i in range(-5,6): box("win",emit("win",(45,110,235),2.2),(i*4.8+1.2,10.78,6.1),(2.6,.06,1.7)); box("w",dk,(i*4.8+1.2,10.7,6.1),(.07,.1,1.7)); box("w",dk,(i*4.8+1.2,10.7,6.1),(2.6,.1,.07))
    for y in(1.5,5,8.5):
        for i in range(-4,5): box("lt",wt,(i*3.6+.8,y,5.6),(2.3,.22,.07)); box("lt",dk,(i*3.6+.8,y,5.68),(2.5,.36,.12),.02)
        box("beam",dk,(0,y,6.0),(60,.24,.5))
    for i,(r,col) in enumerate(((.14,(40,90,190)),(.10,(180,40,36)),(.12,(120,128,140)))): cyl("pipe",mat("p%d"%i,col,.3,.35),(0,9.9-i*.4,4.6-i*.18),r,60,20,axis='X')
    # moving line with cars on it
    for y0 in(4.1,8.2):
        box("cv",dk,(0,y0,.28),(60,2.5,.5),.03); box("cv",steel,(0,y0-1.27,.44),(60,.06,.14)); box("cv",cy,(0,y0-1.30,.25),(60,.03,.05)); box("cv",cy,(0,y0-1.30,.60),(60,.02,.025))
        for i in range(-22,22): cyl("cv",steel,(i*.62+.1,y0,.52),.07,2.3,14,axis='Y')
        for i in range(-3,4):
            M=T((i*6.0+(1.7 if y0<5 else -.8),y0,.60)); show(c,["CarBody","CarGlass","CarTrim"],M)
            for x,r in((1.36,.345),(-1.36,.36)):
                for sd in(-1,1): put(c["Wheel"],M@T((x,sd*.85,r))@Sc(r/.35)).hide_render=False
        if y0<5:
            for i in range(-3,4): arm(T((i*3.0+.25,6.15,0)),-90+random.uniform(-14,14),random.uniform(-6,14),random.uniform(4,24),30)
    for b in bsdf(c["CarBody"]): b.inputs["Coat Weight"].default_value=1; b.inputs["Coat Roughness"].default_value=.03
    # safety rail
    for i in range(-6,8): box("r",yl,(i*1.6-.4,2.35,.5),(.08,.08,1.0),.01)
    for z in(.5,.98): box("r",yl,(0,2.35,z),(26,.06,.07),.01)
    # warning light tower: green is on, the light that the player codes
    X=Vector((2.95,1.15,0)); cyl("tw",dk,X+Vector((0,0,.03)),.17,.06,40,bev=.01); cyl("tw",steel,X+Vector((0,0,.72)),.030,1.4,24)
    for k,(col,on) in enumerate((((90,8,6),0),((92,50,4),0),((40,255,70),1))):
        z=1.50+k*.19; cyl("tw",emit("tg",(4,255,30),1.15) if on else mat("t%d"%k,col,0,.15),X+Vector((0,0,z)),.095,.165,40,bev=.012); cyl("tw",dk,X+Vector((0,0,z+.095)),.10,.025,40)
    cyl("tw",dk,X+Vector((0,0,1.99)),.07,.04,40); lamp("POINT",X+Vector((-.5,-.7,1.7)),30,(40,255,80),.1); lamp("POINT",X+Vector((-.6,.5,1.8)),26,(40,255,80),.1)
    # welding sparks
    sp=[emit("s1",(255,190,90),60),emit("s2",(255,235,190),110),emit("s3",(255,120,40),34)]
    tp=Vector((tip.x,tip.y,.872))
    for i in range(460):
        an=random.uniform(0,2*pi); el=random.uniform(.05,1.35); v=random.uniform(1.2,4.6)*(.6+.4*random.random()); V=Vector((math.cos(an)*math.cos(el),math.sin(an)*math.cos(el),math.sin(el)))*v; tt=random.uniform(.01,.62)**1.15; dt=random.uniform(.006,.022)
        P=lambda q: tp+V*q+Vector((0,0,-4.9*q*q))
        p,q=P(tt),P(tt+dt)
        if p.z<.01 or q.z<.01: continue
        d=q-p; r=random.uniform(.0016,.0042); bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=5,radius1=r*.4,radius2=r,depth=d.length); add("sp",random.choice(sp),bm,T((p+q)/2)@d.to_track_quat('Z','Y').to_matrix().to_4x4())
    bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=3,radius=.022); add("sp",emit("hot",(200,225,255),600),bm,T(tp)); lamp("POINT",tp+Vector((.02,-.05,.09)),130,(170,205,255),.03); lamp("POINT",tp+Vector((.0,-.1,.25)),40,(255,170,90),.08)
    lamp("AREA",(4.4,-3.6,3.6),190,(255,238,215),1.6,(.7,0,1.2)); lamp("AREA",(-2.6,-2.4,3.0),150,(90,160,255),1.4,(.2,0,1.3)); lamp("AREA",(-1.2,2.0,3.2),170,(120,200,255),1.0,(.4,0,1.4))
    lamp("AREA",(0,4.5,5.2),520,(140,180,255),6,(0,10.5,2.5)); camera((3.8,-3.25,1.12),(.70,.75,1.36),29,0,4.0,(1.1,-.1,1.2)); EXPO=.3
elif WHAT=="rocket":
    r=load("rocket"); tr=load("truck"); hide(tr); UP=27
    sky([(0,(.03,.02,.03)),(.495,(.55,.20,.09)),(.53,(.50,.20,.16)),(.60,(.12,.10,.22)),(.72,(.022,.038,.13)),(1,(.004,.010,.045))],(-.25,1,.02),((14,.9,(1,.36,.10)),(90,.8,(1,.55,.2))),stars=-2.5,power=.7)
    for n in("RocketBody","RocketTop","RocketEngines"): r[n].matrix_world=T((0,0,UP))@r[n].matrix_world
    m,t,b,out=newmat("ground"); pos=t.n("NewGeometry").outputs["Position"]; n1=t.n("TexNoise",{"Vector":pos,"Scale":.045,"Detail":10.0}).outputs[0]; n2=t.n("TexNoise",{"Vector":pos,"Scale":1.4,"Detail":8.0}).outputs[0]
    t.L(t.mix(n2,(.018,.018,.022,1),(.06,.056,.054,1)),b.inputs["Base Color"]); t.L(t.m('ADD',t.rng(n1,.44,.54,.03,.5),t.m('MULTIPLY',n2,.06)),b.inputs["Roughness"]); t.L(t.n("Bump",{"Height":n2,"Strength":t.rng(n1,.44,.54,.02,.5),"Distance":.05}).outputs[0],b.inputs["Normal"])
    box("g",m,(0,0,-.35),(6000,6000,.3))
    # flame
    m,t,b,out=newmat("flame"); z=t.n("SeparateXYZ",{0:t.n("TexCoord").outputs["Generated"]}).outputs[2]; tc=t.n("TexCoord").outputs["Object"]; nn=t.n("TexNoise",{"Vector":t.n("VectorMath",{0:tc,1:(.9,.9,.16)},operation='MULTIPLY').outputs[0],"Scale":1.0,"Detail":5.0}).outputs[0]
    fc=t.n("LayerWeight",{"Blend":.45}).outputs["Facing"]; al=t.m('MULTIPLY',t.m('POWER',t.m('SUBTRACT',1.0,fc),1.3),t.rng(t.m('ADD',z,t.m('MULTIPLY_ADD',nn,.5,-.25)),.02,.40)); col=t.ramp(z,(0,(1,.16,.02)),(.45,(1,.34,.06)),(.85,(1,.62,.25)),(1,(1,.85,.6)))
    t.L(t.n("MixShader",{0:al,1:t.n("BsdfTransparent").outputs[0],2:t.n("Emission",{0:col,1:t.rng(z,0,1,2.4,9)}).outputs[0]}).outputs[0],out.inputs[0])
    def flame(rad,ln,seg=64):
        bm=bmesh.new(); rows=[]
        for i in range(41):
            q=i/40; rr=rad*(.62+.75*math.sin(min(q*3.2,1.57))-.55*q**1.6)*(1+.10*math.sin(q*34)*(1-q)); rows.append([bm.verts.new((rr*math.cos(2*pi*k/seg),rr*math.sin(2*pi*k/seg),-ln*q)) for k in range(seg)])
        for u,v in zip(rows,rows[1:]):
            for k in range(seg): bm.faces.new((u[k],u[(k+1)%seg],v[(k+1)%seg],v[k]))
        o=add("fl",m,bm,T((0,0,UP+3.9))); [setattr(p,'use_smooth',True) for p in o.data.polygons]; o.visible_shadow=False; return o
    flame(2.1,27); flame(1.1,15)
    for z,e in((UP+1,30000),(UP-10,90000),(8,170000)): lamp("POINT",(0,-3.4 if z>9 else -6,z),e,(255,140,55),2.5)
    # smoke: many balls melted together, then filled with real fog
    bm=bmesh.new()
    def ball(p,r_): bmesh.ops.create_icosphere(bm,subdivisions=3,radius=r_,matrix=T(p)@R(random.uniform(0,360),'X'))
    for i in range(480):
        an=random.uniform(0,2*pi); d=random.random()**.62*62; h=(1-d/70)*9; q=random.uniform(1.8,6.2)*(1-.35*d/62); ball((math.cos(an)*d,math.sin(an)*d*.8+4,max(q*.45,random.uniform(0,1)*h)),q)
    for i in range(60): z=random.uniform(3,14); q=random.uniform(2.0,4.2); an=random.uniform(0,2*pi); d=random.uniform(3.0,8)*(1.3-z/18); ball((math.cos(an)*d,abs(math.sin(an))*d+3,z),q)
    me=bpy.data.meshes.new("sm"); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new("sm",me); S.collection.objects.link(o)
    q=o.modifiers.new("r","REMESH"); q.mode='VOXEL'; q.voxel_size=.34 if FINAL else .5
    for sc,st_ in((7.0,3.6),(3.0,3.0),(1.3,1.5),(.6,.6)): tx=bpy.data.textures.new("c","CLOUDS"); tx.noise_scale=sc; tx.noise_depth=3; q=o.modifiers.new("d","DISPLACE"); q.texture=tx; q.strength=st_; q.mid_level=.45; q.texture_coords='GLOBAL'
    m,t,b,out=newmat("smoke"); pos=t.n("NewGeometry").outputs["Position"]; nn=t.n("TexNoise",{"Vector":pos,"Scale":.30,"Detail":6.0}).outputs[0]
    v=t.n("VolumePrincipled",{"Color":(.93,.92,.93,1),"Density":t.rng(nn,.30,.62,.7,3.6),"Anisotropy":.25}); t.L(v.outputs[0],out.inputs[1]); m.node_tree.nodes.remove(b); me.materials.append(m)
    # trucks and people-sized things in front
    for M in(T((-34.5,-90,-.18))@R(-28,'Z'),):
        show(tr,["TruckCab","TruckTrailer","TruckAmber","TruckHead","TruckTail"],M)
        for n,x,y in[("TruckWheel",5.0,1.03)]+[("TruckDual",x,.92) for x in(.95,-.38,-4.55,-5.85)]:
            for sd in(-1,1): put(tr[n],M@T((x,sd*y,.52))).hide_render=False
        for s_ in(-1,1): lamp("SPOT",M@Vector((6.4,s_*.8,.9)),1800,(255,240,215),.1,M@Vector((22,s_*1.5,0)),spot_size=.7,spot_blend=.6)
    hl=mat("hill",(10,12,22),0,1)
    for i in range(26): bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=4,radius=1); add("h",hl,bm,T((-1300+i*110+random.uniform(-40,40),1500+random.uniform(-100,200),-8))@Matrix.Diagonal((random.uniform(120,260),90,random.uniform(28,85),1)))
    for i in range(70): box("tn",emit("tn",(255,190,110),12),(random.uniform(-700,700),random.uniform(700,1000),random.uniform(1,9)),(2,2,1.6))
    lamp("AREA",(-60,-90,45),42000,(150,180,255),30,(0,0,45)); lamp("AREA",(75,-60,30),52000,(255,190,135),26,(0,0,45))
    lamp('AREA',(-24,-114,9),6500,(255,205,160),6,(-33,-90,2)); camera((-14,-150,3.0),(-20,0,41.5),32); EXPO=.15; SAMP=420; VS=1
elif WHAT=="car":
    c=load("car"); tr=load("truck"); tu=load("tunnel"); hide(tr); c["Wheel"].hide_render=True
    sky([(0,(.004,.006,.012)),(1,(.006,.010,.02))])
    e=bpy.data.objects.new("move",None); S.collection.objects.link(e); f=e.driver_add("location",0).driver; f.type='SCRIPTED'; f.expression="-frame*0.62"
    for i in range(-14,4):
        for n in tu: q=put(tu[n],T((i*8,0,0))); q.parent=e; q.matrix_parent_inverse=Matrix()
    hide(tu)
    for i in range(-14,4):
        for n in tu:pass
    for o in S.objects:
        if o.parent==e: o.hide_render=False
    for b in bsdf(tu["TunnelRoad"]):
        for l in list(b.inputs["Roughness"].links): c.setdefault("_",None); tu["TunnelRoad"].data.materials[0].node_tree.links.remove(l)
        b.inputs["Roughness"].default_value=.16
    # coloured strips so the red paint gets blue reflections
    cy=emit("cy",(40,190,255),11); mg=emit("mg",(255,60,150),9)
    for sd,mm in((-1,cy),(1,cy)): box("n",mm,(-40,sd*5.12,2.75),(150,.05,.09)); box("n",mm,(-40,sd*4.86,.30),(150,.04,.05))
    # trim the grille bars that poke out through the side of the bumper
    mw=c["CarTrim"].matrix_world.copy(); iv=mw.inverted()
    for v in c["CarTrim"].data.vertices:
        p=mw@v.co
        if min(abs(p.x-1.97),abs(p.x-2.02))<.006 and .83<abs(p.y)<.85 and min(abs(p.z-q) for q in(.261,.269,.306,.314,.351,.359))<.0015: p.y=math.copysign(.70,p.y); v.co=iv@p
    M=T((0,-.35,0)); 
    for n in("CarBody","CarGlass","CarTrim","HeadLights","TailLights"): c[n].matrix_world=M@c[n].matrix_world
    for b in bsdf(c["CarBody"]): b.inputs["Coat Weight"].default_value=1; b.inputs["Coat Roughness"].default_value=.02
    for b in bsdf(c["HeadLights"]): b.inputs["Emission Strength"].default_value=30
    def wheel(src,p,r0,r,st): q=put(src,T(p)@Sc(r/r0)); q.hide_render=False; q.rotation_mode='XYZ'; spin(q,1,.62/r,st); return q
    for x,r in((1.36,.345),(-1.36,.36)):
        for sd in(-1,1): wheel(c["Wheel"],M@Vector((x,sd*.85,r)),.35,r,x)
    M=T((-10.2,2.75,0)); show(tr,["TruckCab","TruckTrailer","TruckAmber","TruckHead","TruckTail"],M)
    for n,x,y in[("TruckWheel",5.0,1.03)]+[("TruckDual",x,.92) for x in(.95,-.38,-4.55,-5.85)]:
        for sd in(-1,1): wheel(tr[n],M@Vector((x,sd*y,.52)),.52,.52,x)
    for s_ in(-1,1): lamp("SPOT",(2.25,-.35+s_*.75,.58),900,(235,242,255),.05,(14,-.35+s_*1.3,0),spot_size=.8,spot_blend=.7); lamp("SPOT",(-3.9,2.75+s_*.8,.9),1100,(255,244,225),.08,(9,2.75+s_*1.2,0),spot_size=.7,spot_blend=.7)
    lamp("AREA",(5.2,-3.6,2.6),260,(255,240,225),1.6,(.6,-.35,.6)); lamp("AREA",(1.5,-4.4,3.2),130,(150,200,255),2.4,(0,-.35,.6)); lamp("AREA",(3.6,3.4,3.6),110,(255,225,190),1.6,(-2,1.5,1)); lamp("AREA",(-1,2.0,4.6),300,(255,236,210),2.2,(0,-.35,.8))
    camera((6.2,-3.05,.72),(-1.25,.62,1.22),30,0,8,(1.7,-.9,.6)); S.render.use_motion_blur=True; S.render.motion_blur_shutter=.9; EXPO=.6; S.frame_set(5)
elif WHAT=="drone":
    d=load("drone"); bi=load("bird"); hide(bi); K=10; d["Prop"].hide_render=True; SUN=Vector((-1,.62,.045)).normalized()
    sky([(0,(.10,.03,.04)),(.49,(.85,.26,.10)),(.52,(.95,.36,.13)),(.57,(.62,.22,.20)),(.66,(.20,.11,.26)),(.80,(.05,.05,.19)),(1,(.015,.022,.10))],SUN,((9,.55,(1,.32,.08)),(120,1.6,(1,.55,.2)),(2600,26,(1,.78,.45))),power=.85)
    M=R(12,'X')@R(-9,'Y')@R(8,'Z')@Sc(K)
    for n in("DroneBody","DroneCam","DroneLedG","DroneLedR"): d[n].matrix_world=M@d[n].matrix_world
    for b in bsdf(d["DroneBody"]): b.inputs["Coat Weight"].default_value=.6; b.inputs["Coat Roughness"].default_value=.08
    for i,(sx,sy) in enumerate(((-1,-1),(-1,1),(1,-1),(1,1))):
        h=bpy.data.objects.new("hub",None); S.collection.objects.link(h); h.matrix_world=M@T((sx*.20,sy*.235,.067)); q=put(d["Prop"],Matrix()); q.hide_render=False; q.parent=h; q.matrix_parent_inverse=Matrix(); q.matrix_basis=Matrix(); spin(q,2,1.5*(1 if i in(0,3) else -1),i*.8)
    for (sx,sy,rgb) in((1,1,(255,40,30)),(1,-1,(255,40,30)),(-1,1,(50,255,100)),(-1,-1,(50,255,100))): lamp("POINT",M@Vector((sx*.21,sy*.235,-.01)),14,rgb,.05)
    # sea
    SEA=-22; m,t,b,out=newmat("sea"); pos=t.n("NewGeometry").outputs["Position"]; bn=None
    for s_,di,st_ in((.035,9,1.0),(.16,5,.55),(.7,1.4,.35)):
        nn=t.n("TexNoise",{"Vector":t.n("VectorMath",{0:pos,1:(1,1.9,1)},operation='MULTIPLY').outputs[0],"Scale":s_,"Detail":4.0}).outputs[0]; ins={"Height":nn,"Strength":st_,"Distance":di*.35}; 
        if bn: ins["Normal"]=bn
        bn=t.n("Bump",ins).outputs[0]
    t.L(bn,b.inputs["Normal"]); b.inputs["Base Color"].default_value=(.012,.03,.06,1); b.inputs["Roughness"].default_value=.10; box("sea",m,(0,0,SEA-.5),(16000,16000,1))
    def at(a,dist,z=SEA): v=Vector((SUN.x,SUN.y,0)).normalized(); v=Matrix.Rotation(math.radians(a),3,'Z')@v; return Vector((v.x*dist,v.y*dist,z))   # a: degrees left of the sun
    hm=[mat("h%d"%i,c_,0,1) for i,c_ in enumerate(((70,34,50),(104,52,60),(142,76,72)))]
    for i in range(34):
        a=random.uniform(8,48)*random.choice((-1,1)); k=random.randrange(3); bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=5,radius=1)
        for v in bm.verts: v.co*=1+.10*math.sin(v.co.x*7+i)*math.sin(v.co.y*6+i*2)
        add("h",hm[k],bm,T(at(a,1500+k*700,SEA-6))@Matrix.Diagonal((random.uniform(180,380),random.uniform(180,380),random.uniform(40,105)*(1+k*.35),1)))
    # town with lit windows
    m,t,b,out=newmat("town"); br=t.n("TexBrick",{"Vector":t.n("VectorMath",{0:t.n("TexCoord").outputs["Object"],1:(1,1,1)},operation='MULTIPLY').outputs[0],"Color1":(1,1,1,1),"Color2":(0,0,0,1),"Mortar":(0,0,0,1),"Scale":.042,"Mortar Size":.055,"Bias":0.0}); b.inputs["Base Color"].default_value=(.10,.05,.07,1); b.inputs["Emission Color"].default_value=(1,.62,.25,1)
    cx=t.n("SeparateXYZ",{0:t.n("TexCoord").outputs["Object"]}); vv=t.n("CombineXYZ",{0:t.m('ADD',cx.outputs[0],cx.outputs[1]),1:cx.outputs[2]}); t.L(vv.outputs[0],br.inputs["Vector"]); t.L(t.m('MULTIPLY',t.rng(t.n("SeparateColor",{0:br.outputs[0]}).outputs[0],.60,.75),.95),b.inputs["Emission Strength"])
    for i in range(26): h=random.uniform(24,120)*(1 if i%4 else 1.35); w=random.uniform(20,40); p=at(-random.uniform(12,34),random.uniform(1050,1300)); box("tw",m,p+Vector((0,0,h/2)),(w,w,h),0,rot=random.uniform(0,1.5))
    # lighthouse
    P=at(-8.2,430); wh=mat("lw",(235,225,215),0,.6); rd=mat("lr",(190,36,30),0,.5); rock=mat("rock",(46,30,34),0,1); bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=4,radius=1)
    for v in bm.verts: v.co*=1+.12*math.sin(v.co.x*9)*math.cos(v.co.y*8)
    add("rk",rock,bm,T(P)@Matrix.Diagonal((30,22,7,1)))
    for i in range(6): cyl("lh",rd if i%2 else wh,P+Vector((0,0,8.5+i*5)),4.4-i*.38,5,40,r2=4.4-(i+1)*.38)
    cyl("lh",hm[0],P+Vector((0,0,36.6)),3.2,.8,40); cyl("lh",emit("ll",(255,225,150),40),P+Vector((0,0,39)),1.5,4,32); cyl("lh",rd,P+Vector((0,0,42.6)),2.4,3.2,40,r2=.1)
    # wind turbines
    for i in range(5):
        P=at(9+i*3.6,780+i*40); bar_h=95; cyl("wt",wh,P+Vector((0,0,bar_h/2)),2.0,bar_h,24,r2=1.1); F=(-P).normalized().to_track_quat('Z','Y').to_matrix().to_4x4(); F.translation=P+Vector((0,0,bar_h))-P.normalized()*4
        for k in range(3): bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=12,radius1=1.7,radius2=.3,depth=48); add("wt",wh,bm,F@R(k*120+i*37,'Z')@T((0,24,0))@R(-90,'X')@Matrix.Diagonal((1,.35,1,1)))
    # crows
    def crow(p,sz,head,flap,bank=0):
        M=T(p)@R(head,'Z')@R(bank,'X')@Sc(sz); show(bi,["BirdBody"],M)
        for s_,sd in(("L",1),("R",-1)): I=M@T((.02,sd*.045,.018))@R(sd*flap,'X'); show(bi,["WingIn"+s_],I); show(bi,["WingOut"+s_],I@T((.065,sd*.20,0))@R(-sd*flap*.75,'X'))
    CAM=Vector((9.4,-6.2,-1.7)); TO=Vector((-1.2,2.3,.55)); cam=camera(CAM,TO,31,3,5.6,(.6,-.4,0)); C=cam.matrix_world
    def scr(x,y,dist): return C@Vector((x*dist*18/31,y*dist*18/31,-dist))   # x -1..1 across the picture
    for x,y,ds,sz,hd,fl,bk in((.10,.40,24,2.6,20,26,-14),(-.86,.10,21,2.8,28,-14,8),(-.40,-.02,30,3.0,16,34,0),(-.26,.13,42,3.1,24,12,0),(-.55,.17,46,3.1,24,-20,5),(.72,.36,34,3.0,22,30,-6),(.86,.26,44,3.1,20,-12,0),(.58,.45,52,3.2,20,22,0)): crow(scr(x,y,ds),sz,hd,fl,bk)
    lamp("SUN",(0,0,0),4.2,(255,150,70),.02,-SUN); lamp("AREA",CAM+Vector((2,-1,5)),2300,(255,214,190),5,(0,0,0)); lamp("AREA",(2,-9,-3),1100,(140,160,255),5,(0,0,0))
    S.render.use_motion_blur=True; S.render.motion_blur_shutter=1.0
    for o in S.objects:
        if o.name.startswith("Prop"): o.cycles.motion_steps=5
    EXPO=.1; S.frame_set(3)
W,H=(1920,1080) if FINAL else (960,540)
S.render.resolution_x,S.render.resolution_y=W,H; S.render.engine='CYCLES'; S.cycles.samples=SAMP if FINAL else (48 if not VS else 64); S.cycles.use_denoising=True; S.cycles.use_adaptive_sampling=True; S.cycles.adaptive_threshold=.01 if FINAL else .05; S.cycles.sample_clamp_indirect=8
if VS: S.cycles.volume_bounces=4; S.cycles.max_bounces=10
S.cycles.transparent_max_bounces=24
S.view_settings.view_transform='AgX'; S.view_settings.look='AgX - Medium High Contrast'; S.view_settings.exposure=EXPO; S.render.filepath=os.path.join(HERE,f"{WHAT}_{'render' if FINAL else 'test'}.png"); bpy.ops.render.render(write_still=True); print("DONE",WHAT)

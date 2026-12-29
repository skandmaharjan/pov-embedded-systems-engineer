# POV thumbnail. Run from the blender folder: blender -b --factory-startup -P ../store-page/thumb.py -- test|final
import sys,os,json,math; sys.path.insert(0,os.getcwd())
from lib import *; import bake
from bpy_extras.object_utils import world_to_camera_view
FINAL='final' in sys.argv; ICON='icon' in sys.argv; PRE='icon_' if ICON else ''; OUT=os.path.abspath("../store-page/")+"/"
reset(); bake.gpu(); S=bpy.context.scene; R=lambda a,x:Matrix.Rotation(math.radians(a),4,x); T=lambda *v:Matrix.Translation(v)
bpy.ops.import_scene.gltf(filepath=os.path.abspath("Bench.glb"))
for o in list(bpy.context.selected_objects):
    if o.name in("UsbCable",): bpy.data.objects.remove(o)
    elif o.name=="Keyboard": o.location.y+=.61
    elif o.name=="Drawers": o.location.x-=1.1
bpy.ops.import_scene.gltf(filepath=os.path.abspath("Board.glb")); BO=list(bpy.context.selected_objects)
for o in list(BO):
    if o.name.startswith("UsbCable"): BO.remove(o); bpy.data.objects.remove(o)
# screen
m=bpy.data.materials.new("scr"); m.use_nodes=True; n=m.node_tree; b=n.nodes["Principled BSDF"]; t=n.nodes.new("ShaderNodeTexImage"); t.image=bpy.data.images.load(OUT+"screen.png")
n.links.new(t.outputs[0],b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value=2.4; b.inputs["Base Color"].default_value=(0,0,0,1)
me=bpy.data.meshes.new("s"); me.from_pydata([(-2.5,2.515,1.31),(2.5,2.515,1.31),(2.5,2.515,4.12),(-2.5,2.515,4.12)],[],[(0,1,2,3)]); uv=me.uv_layers.new()
for i,u in enumerate([(0,0),(1,0),(1,1),(0,1)]): uv.data[i].uv=u
me.materials.append(m); o=bpy.data.objects.new("s",me); S.collection.objects.link(o)
# camera = the player's eyes
c=bpy.data.cameras.new("c"); c.lens=58 if ICON else 27; c.clip_start=.01; cam=bpy.data.objects.new("c",c); S.collection.objects.link(cam); S.camera=cam
loc=Vector((0,-4.9,4.15)); to=Vector((-.12,1.0,2.12)); cam.location=loc; cam.rotation_euler=(to-loc).to_track_quat('-Z','Y').to_euler(); bpy.context.view_layer.update(); C=cam.matrix_world.copy()
c.dof.use_dof=True; c.dof.focus_distance=1.84; c.dof.aperture_fstop=5.6; 
# board held up
SH=T(-.2,.17,0) if ICON else T(0,0,0); C0=C; C=C@SH   # the icon moves board, hands and iron to the middle
BM=C@T(.2,-.2,-1.86)@R(-17,'X')@R(-6,'Y')@R(-11,'Z')
for o in BO: o.matrix_world=BM@o.matrix_world
LED={"Led1":(255,40,30),"LedRgb":(40,120,255),"LedPower":(60,255,90)}
for k,rgb in LED.items():
    o=bpy.data.objects[k]; mm=mat("led"+k,rgb,emit=30); o.data.materials.clear(); o.data.materials.append(mm)
    l=bpy.data.lights.new(k,"POINT"); l.energy=.25; l.color=lin(rgb)[:3]; l.shadow_soft_size=.01; q=bpy.data.objects.new(k+"L",l); S.collection.objects.link(q)
    ctr=sum((Vector(v) for v in o.bound_box),Vector())/8; q.location=o.matrix_world@ctr+(BM.to_3x3()@Vector((0,0,.05)))
G.clear()
SK=mat("skin",(190,118,80),rough=.45); W=.4
def arm(a,b,roll):
    a=C@Vector(a); b=C@Vector(b); d=(a-b); L=d.length; M=T(*b)@d.to_track_quat('Z','Y').to_matrix().to_4x4()@R(roll,'Z')
    for z0,z1,w in((0,.15,W),(.158,.62,W),(.628,L+.6,W)):
        o=box("arm",SK,(0,0,(z0+z1)/2),(w,w,z1-z0),.028,4); o.matrix_world=M@o.matrix_world
        for p in o.data.polygons: p.use_smooth=True
arm((-1.05,-1.25,-1.0),(-.2,-.5,-2.06),12)   # left hand, behind the board
HAND=Vector((1.0,-.4,-1.62)); arm((1.5,-1.2,-.9),tuple(HAND),-15)
# soldering iron in the right hand, tip on the pins
TIP=Vector((.43,-.19,-1.74)); d=(HAND+Vector((-.09,.06,.0))-TIP); M=C@T(*TIP)@d.to_track_quat('Z','Y').to_matrix().to_4x4()
org=mat("org",(255,110,25),rough=.4); blk=mat("blk",(22,22,24),rough=.5); st=mat("st",(205,208,214),1,.22); hot=mat("hot",(255,120,40),emit=9)
def add_i(o): o.matrix_world=M@o.matrix_world
add_i(cyl("i",hot,(0,0,.018),.003,.036,24,r2=.012)); add_i(cyl("i",st,(0,0,.14),.013,.21,32,r2=.019)); add_i(cyl("i",st,(0,0,.255),.032,.03,32)); add_i(cyl("i",blk,(0,0,.29),.047,.04,32))
add_i(cyl("i",org,(0,0,.55),.052,.48,40,r2=.06)); add_i(cyl("i",blk,(0,0,.86),.06,.14,40,r2=.03))
for k in range(5): add_i(cyl("i",blk,(0,0,.36+k*.035),.058,.014,40))
for nm in("PcbTop","PcbTop2"):   # a stronger blue so it reads when the picture is small
    mt=bpy.data.objects[nm].data.materials[0]; nt=mt.node_tree; bs=next(x for x in nt.nodes if x.type=="BSDF_PRINCIPLED"); l=bs.inputs["Base Color"].links[0]; g=nt.nodes.new("ShaderNodeHueSaturation"); g.inputs["Saturation"].default_value=1.25; g.inputs["Value"].default_value=2.1; src=l.from_socket; nt.links.new(src,g.inputs["Color"]); nt.links.new(g.outputs[0],bs.inputs["Base Color"])
# light: warm lamp, cool screen, soft front so hands and board read well
world(.35,(80,115,180)); area((1.98,.7,4.0),(.3,-1,.2),.6,150,(255,205,150)); area((0,2.3,2.9),(0,-3,2),2.6,60,(110,175,255))
p=C@Vector((-1.4,1.5,-.2)); area(p,C@Vector((0,-.2,-1.8)),1.0,16,(255,244,230)); p=C@Vector((1.6,.9,-.6)); area(p,C@Vector((.1,-.2,-1.8)),.7,9,(255,190,130)); 
p=C@Vector((-1.5,-.2,-2.6)); area(p,C@Vector((0,-.2,-1.8)),.6,14,(90,170,255))
if not ICON:   # the owner's mini figure, really standing on the desk
    def desk(px,py):   # where a spot in the picture (1920x1080) lands on the desk top
        d=C0.to_3x3()@Vector(((px-960)/1920*36/27,(540-py)/1920*36/27,-1)); o=C0.translation; return o+d*((.004-o.z)/d.z)
    P=desk(500,852); print("DESK",tuple(P)); r=.42; Z=.08
    cyl("stand",mat("standm",(24,26,30),rough=.35),(P.x,P.y,P.z+Z/2),r,Z,64,bev=.012)
    iw,ih=465,558; u=5.86*.1251/5.45*1.32/5.0; h=ih*.0033; w=iw*.0033; view=Vector((0,-1,0)); q=(C0@R(-2.5,'Z')).to_3x3(); rt=q@Vector((1,0,0)); up=q@Vector((0,1,0))
    fx=(866-630)/iw; b0=P+Vector((0,0,Z+.002))-rt*(w*fx)+view*.1
    me=bpy.data.meshes.new("me"); me.from_pydata([b0,b0+rt*w,b0+rt*w+up*h,b0+up*h],[],[(0,1,2,3)]); uv=me.uv_layers.new()
    for i,q in enumerate([(0,0),(1,0),(1,1),(0,1)]): uv.data[i].uv=q
    mm=bpy.data.materials.new("me"); mm.use_nodes=True; n=mm.node_tree; bs=n.nodes["Principled BSDF"]; tx=n.nodes.new("ShaderNodeTexImage"); tx.image=bpy.data.images.load(OUT+"me_nostand.png")
    n.links.new(tx.outputs[0],bs.inputs["Base Color"]); n.links.new(tx.outputs[0],bs.inputs["Emission Color"]); n.links.new(tx.outputs[1],bs.inputs["Alpha"]); bs.inputs["Emission Strength"].default_value=.2; bs.inputs["Roughness"].default_value=.6
    me.materials.append(mm); o=bpy.data.objects.new("me",me); S.collection.objects.link(o); l=P+Vector((.9,-1.0,1.5)); area(l,P+Vector((0,0,.5)),.35,5,(255,220,180))
S.render.resolution_x,S.render.resolution_y=(1024,1024) if ICON else (1920,1080)
bpy.context.view_layer.update()
pts={k:list(world_to_camera_view(S,cam,bpy.data.objects[k+"L"].location))[:2] for k in LED}; pts["tip"]=list(world_to_camera_view(S,cam,C@TIP))[:2]; json.dump(pts,open(OUT+PRE+"points.json","w"))
S.render.engine='CYCLES'; S.cycles.samples=220 if FINAL else 40; S.cycles.use_denoising=True; S.render.resolution_x,S.render.resolution_y=((1024,1024) if FINAL else (512,512)) if ICON else ((1920,1080) if FINAL else (960,540))
S.view_settings.view_transform='AgX'; S.view_settings.look='AgX - Medium High Contrast'; S.view_settings.exposure=.9; S.render.filepath=OUT+PRE+("render.png" if FINAL else "test.png"); bpy.ops.render.render(write_still=True); print("DONE")

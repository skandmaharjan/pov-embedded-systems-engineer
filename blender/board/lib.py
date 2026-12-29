import bpy,bmesh,math
from mathutils import Matrix,Vector
def lin(c): return tuple((v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4) for v in (x/255 for x in c))+(1,)
MATS={}
def mat(n,rgb=(128,128,128),metal=0,rough=.5,emit=0,alpha=1):
    if n in MATS: return MATS[n]
    m=bpy.data.materials.new(n); m.use_nodes=True; b=m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value=lin(rgb); b.inputs["Metallic"].default_value=metal; b.inputs["Roughness"].default_value=rough
    if emit: b.inputs["Emission Color"].default_value=lin(rgb); b.inputs["Emission Strength"].default_value=emit
    if alpha<1: b.inputs["Alpha"].default_value=alpha
    MATS[n]=m; return m
G={}
def add(group,m,bm,mx=None):
    if mx is not None: bmesh.ops.transform(bm,matrix=mx,verts=bm.verts)
    me=bpy.data.meshes.new("t"); bm.to_mesh(me); bm.free(); me.materials.append(m)
    o=bpy.data.objects.new("t",me); bpy.context.collection.objects.link(o); G.setdefault((group,m.name),[]).append(o); return o
def box(g,m,c,s,bev=0,seg=2,rot=0):
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=s,verts=bm.verts)
    if bev: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bev,segments=seg,affect='EDGES',profile=.5)
    return add(g,m,bm,Matrix.Translation(c)@Matrix.Rotation(rot,4,'Z'))
def cyl(g,m,c,r,h,n=24,r2=None,bev=0,axis='Z'):
    bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=h)
    if bev:
        e=[e for e in bm.edges if abs(e.verts[0].co.z-e.verts[1].co.z)<1e-5 and e.verts[0].co.z>0]
        bmesh.ops.bevel(bm,geom=e,offset=bev,segments=3,affect='EDGES',profile=.5)
    R=Matrix() if axis=='Z' else Matrix.Rotation(math.pi/2,4,'X' if axis=='Y' else 'Y')
    return add(g,m,bm,Matrix.Translation(c)@R)
def poly(g,m,pts,z0,z1,bev=0,mx=None):
    bm=bmesh.new(); f=bm.faces.new([bm.verts.new((x,y,z0)) for x,y in pts]); r=bmesh.ops.extrude_face_region(bm,geom=[f])
    bmesh.ops.translate(bm,vec=(0,0,z1-z0),verts=[v for v in r['geom'] if isinstance(v,bmesh.types.BMVert)])
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    if bev: bmesh.ops.bevel(bm,geom=[e for e in bm.edges if e.verts[0].co.z==e.verts[1].co.z],offset=bev,segments=2,affect='EDGES')
    return add(g,m,bm,mx)
def tube(g,m,pts,r,n=12,res=10):
    cu=bpy.data.curves.new("c","CURVE"); cu.dimensions='3D'; cu.bevel_depth=r; cu.bevel_resolution=max(1,n//4); cu.use_fill_caps=True; cu.resolution_u=res
    s=cu.splines.new('BEZIER'); s.bezier_points.add(len(pts)-1)
    for b,p in zip(s.bezier_points,pts): b.co=p; b.handle_left_type=b.handle_right_type='AUTO'
    o=bpy.data.objects.new("t",cu); bpy.context.collection.objects.link(o); me=bpy.data.meshes.new_from_object(o); bpy.data.objects.remove(o)
    bm=bmesh.new(); bm.from_mesh(me); return add(g,m,bm)
def text(g,m,s,c,size,rz=0,ext=.02,font="arialbd.ttf",R=None):
    cu=bpy.data.curves.new("f","FONT"); cu.body=s; cu.size=size; cu.align_x='CENTER'; cu.align_y='CENTER'; cu.extrude=ext; cu.resolution_u=2; cu.font=bpy.data.fonts.load("C:/Windows/Fonts/"+font,check_existing=True)
    o=bpy.data.objects.new("t",cu); bpy.context.collection.objects.link(o); me=bpy.data.meshes.new_from_object(o); bpy.data.objects.remove(o)
    bm=bmesh.new(); bm.from_mesh(me); return add(g,m,bm,Matrix.Translation(c)@(R or Matrix.Rotation(rz,4,'Z')))
def finish(scale,angle=35):
    out=[]
    for (g,m),obs in G.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active=obs[0]
        if len(obs)>1: bpy.ops.object.join()
        o=bpy.context.view_layer.objects.active; o.name=o.data.name=f"{g}__{m}"
        o.data.transform(Matrix.Scale(scale,4))
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle)) if hasattr(bpy.ops.object,'shade_smooth_by_angle') else None
        o.data.calc_loop_triangles(); out.append(o); print("OBJ",o.name,len(o.data.loop_triangles))
    print("TOTAL",sum(len(o.data.loop_triangles) for o in out)); return out
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
def world(s=.5,rgb=(150,170,200)):
    w=bpy.data.worlds.new("w"); bpy.context.scene.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=lin(rgb); w.node_tree.nodes["Background"].inputs[1].default_value=s
def area(loc,to,size,e,rgb=(255,255,255)):
    l=bpy.data.lights.new("a","AREA"); l.size=size; l.energy=e; l.color=lin(rgb)[:3]; o=bpy.data.objects.new("a",l); bpy.context.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector(to)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
def shot(path,loc,to,lens=50,res=(1280,800),samples=48,fstop=0):
    s=bpy.context.scene; c=bpy.data.cameras.new("c"); c.lens=lens; c.clip_start=.01; o=bpy.data.objects.new("c",c); bpy.context.collection.objects.link(o); o.location=loc
    o.rotation_euler=(Vector(to)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); s.camera=o
    if fstop: c.dof.use_dof=True; c.dof.focus_distance=(Vector(to)-Vector(loc)).length; c.dof.aperture_fstop=fstop
    s.render.engine='CYCLES'; s.cycles.samples=samples; s.cycles.use_denoising=True; s.render.resolution_x,s.render.resolution_y=res; s.view_settings.view_transform='AgX'; s.render.filepath=path; bpy.ops.render.render(write_still=True); bpy.data.objects.remove(o)
def glb(path,obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_apply=True,export_yup=True)

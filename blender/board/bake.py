# Gives every object realistic surfaces, then bakes them into images Roblox can use.
import bpy,math,os
import numpy as np
from lib import G
FLAT={"LampBulb","MonitorScreen","Led1","LedRgb","LedPower","LedDebug","MonitorLed","SolderScreen","MeterScreen"}
def gpu():
    s=bpy.context.scene; s.render.engine='CYCLES'
    try:
        p=bpy.context.preferences.addons['cycles'].preferences
        for t in('OPTIX','CUDA'):
            try: p.compute_device_type=t; break
            except Exception: pass
        p.get_devices(); [setattr(d,'use',True) for d in p.devices]; s.cycles.device='GPU'; print("GPU",p.compute_device_type)
    except Exception as e: print("cpu",e)
def join(scale,angle=40):
    out=[]
    names={}
    for (g,m),obs in G.items(): names.setdefault(g,[]).extend(obs)
    for g,obs in names.items():
        bpy.ops.object.select_all(action='DESELECT')
        for o in obs: o.select_set(True)
        bpy.context.view_layer.objects.active=obs[0]
        if len(obs)>1: bpy.ops.object.join()
        o=bpy.context.view_layer.objects.active; o.name=o.data.name=g
        from mathutils import Matrix
        o.data.transform(Matrix.Scale(scale,4)); bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
        o.data.calc_loop_triangles(); n=len(o.data.loop_triangles); print("OBJ",g,n); assert n<20000,g; out.append(o)
    return out
def surface(m):
    """Rebuild a flat material as colour / roughness / metal / bump sockets with real-world detail. 1 unit = 10 cm."""
    nt=m.node_tree; b=nt.nodes["Principled BSDF"]; N=nt.nodes.new; L=nt.links.new; n=m.name
    def noise(scale,detail=4,vec=None,rough=.55):
        t=N("ShaderNodeTexNoise"); t.inputs["Scale"].default_value=scale; t.inputs["Detail"].default_value=detail; t.inputs["Roughness"].default_value=rough; L(vec or pos,t.inputs["Vector"]); return t.outputs[0]
    def ramp(x,a,b_,lo=0,hi=1):
        t=N("ShaderNodeMapRange"); t.inputs[1].default_value=a; t.inputs[2].default_value=b_; t.inputs[3].default_value=lo; t.inputs[4].default_value=hi; L(x,t.inputs[0]); return t.outputs[0]
    def math_(op,x,y):
        t=N("ShaderNodeMath"); t.operation=op
        for i,v in enumerate((x,y)):
            if isinstance(v,(int,float)): t.inputs[i].default_value=v
            else: L(v,t.inputs[i])
        return t.outputs[0]
    def mix(f,a,b_,mode='MIX'):
        t=N("ShaderNodeMix"); t.data_type='RGBA'; t.blend_type=mode; 
        for s,v in((t.inputs[0],f),(t.inputs[6],a),(t.inputs[7],b_)):
            if isinstance(v,(int,float)): s.default_value=v
            elif isinstance(v,tuple): s.default_value=v
            else: L(v,s)
        return t.outputs[2]
    geo=N("ShaderNodeNewGeometry"); pos=geo.outputs["Position"]
    def stretch(v):
        t=N("ShaderNodeVectorMath"); t.operation='MULTIPLY'; L(pos,t.inputs[0]); t.inputs[1].default_value=v; return t.outputs[0]
    c0=tuple(b.inputs["Base Color"].default_value); r0=b.inputs["Roughness"].default_value; m0=b.inputs["Metallic"].default_value
    dk=lambda k:tuple(v*k for v in c0[:3])+(1,)
    col,rough,metal,h,bs=None,None,m0,None,.1
    if n.startswith("PcbTop"):
        col=b.inputs["Base Color"].links[0].from_socket; rough=b.inputs["Roughness"].links[0].from_socket; metal=b.inputs["Metallic"].links[0].from_socket
    elif n.startswith("Wood"):
        sx=N("ShaderNodeSeparateXYZ"); L(pos,sx.inputs[0]); pl=math_('FLOOR',math_('DIVIDE',math_('ADD',sx.outputs[1],2.85),1.1),0)
        off=N("ShaderNodeCombineXYZ"); L(math_('MULTIPLY',pl,7.3),off.inputs[0]); L(math_('MULTIPLY',pl,3.1),off.inputs[2])
        a=N("ShaderNodeVectorMath"); L(stretch((.35,3.2,3.2)),a.inputs[0]); L(off.outputs[0],a.inputs[1]); v=a.outputs[0]
        warp=noise(1.1,3,v); w2=N("ShaderNodeVectorMath"); L(v,w2.inputs[0]); cw=N("ShaderNodeCombineXYZ"); L(math_('MULTIPLY',warp,1.6),cw.inputs[1]); L(cw.outputs[0],w2.inputs[1])
        rings=noise(3.2,8,w2.outputs[0],.65); fine=noise(1,6,stretch((3,95,95)),.7)
        g1=ramp(rings,.34,.66); g2=ramp(fine,.35,.7)
        col=mix(g1,(.075,.031,.012,1),(.30,.145,.062,1)); col=mix(math_('MULTIPLY',g2,.45),col,(.045,.018,.008,1))
        wn=N("ShaderNodeTexWhiteNoise"); wn.noise_dimensions='1D'; L(pl,wn.inputs["W"]); col=mix(1.0,col,mix(wn.outputs[0],(.72,.70,.68,1),(1.12,1.1,1.06,1)),'MULTIPLY')
        rough=math_('ADD',ramp(noise(2.5,5),.3,.7,.34,.5),math_('MULTIPLY',g2,.14)); h=math_('SUBTRACT',math_('MULTIPLY',g1,.3),math_('MULTIPLY',g2,.6)); bs=.22
    elif n in("MatRubber",):
        sp=ramp(noise(75,2),.35,.65); bl=ramp(noise(1.6,5),.3,.7); col=mix(bl,mix(sp,dk(.75),dk(1.12)),mix(sp,dk(.95),dk(1.3))); rough=ramp(noise(3,6),.3,.7,.66,.88); h=noise(60,3); bs=.25
    elif n in("Wall","Pegboard","PegHole"):
        col=mix(ramp(noise(.7,6),.3,.7),dk(.8),dk(1.15)); rough=ramp(noise(4,4),.3,.7,.8,.95); h=noise(14 if n=="Wall" else 40,4); bs=.16
    elif m0>.5:
        st=noise(1,5,stretch((160,4,160)),.7) if n=="Aluminium" else noise(30,4)
        col=mix(ramp(st,.3,.7),dk(.82),dk(1.06)); smudge=ramp(noise(5,6),.4,.75,0,.05); rough=math_('ADD',ramp(st,.3,.7,max(r0-.07,.12),r0+.1),smudge); h=st; bs=.05
    elif n in("Sponge",):
        p=ramp(noise(26,3),.42,.55); col=mix(p,dk(.35),c0); rough=.98; h=p; bs=.9
    elif n in("Coffee","MeterLcd","LightSensor","Screen"):
        col=c0; rough=r0
    elif n in("ChipBody",):
        col=mix(ramp(noise(260,2),.3,.7),dk(.8),dk(1.2)); rough=ramp(noise(40,4),.3,.7,.58,.74); h=noise(320,2); bs=.12
    else:   # moulded plastic: fine grain, faint finger marks, slightly dusty
        fs=170 if "Cap" in n or n in("BlackPlastic",) else 110
        col=mix(ramp(noise(2.2,6),.35,.7),dk(.9),dk(1.06)); smudge=ramp(noise(3.5,7,rough=.7),.45,.72,0,.2); rough=math_('ADD',ramp(noise(fs,2),.3,.7,max(r0-.08,.15),r0+.03),smudge); h=noise(fs,2); bs=.1
    ao=N("ShaderNodeAmbientOcclusion"); ao.samples=16; ao.inputs["Distance"].default_value=.55 if n in("Wall","Pegboard","PegHole","MatRubber","MatLine") or n.startswith("Wood") else .12
    if n in("PcbTop","PcbTop2","BoardEdge","Tin","LedCream","ChipBody") : ao.inputs["Distance"].default_value=.06
    col=mix(1.0,col,mix(ramp(ao.outputs[1],.15,1),(.30,.30,.33,1),(1,1,1,1)),'MULTIPLY')
    if h is not None:
        bu=N("ShaderNodeBump"); bu.inputs["Strength"].default_value=bs; bu.inputs["Distance"].default_value=.01; L(h,bu.inputs["Height"]); L(bu.outputs[0],b.inputs["Normal"])
    orm=N("ShaderNodeCombineColor"); orm.inputs[0].default_value=0
    for i,v in((1,rough),(2,metal)):
        if isinstance(v,(int,float)): orm.inputs[i].default_value=v
        else: L(v,orm.inputs[i])
    e1=N("ShaderNodeEmission"); L(col,e1.inputs[0]); e2=N("ShaderNodeEmission"); L(orm.outputs[0],e2.inputs[0])
    out=[x for x in nt.nodes if x.type=='OUTPUT_MATERIAL'][0]
    return dict(nt=nt,out=out.inputs[0],color=e1.outputs[0],orm=e2.outputs[0],bsdf=b.outputs[0])
SIZE={"Desk":2048,"Mat":2048,"PcbTop":2048,"PcbTop2":2048,"SmallA":1024,"SmallB":1024,"ChipLegs":1024,"Jumpers":1024,"JumperPins":1024,"Buttons":1024,"Ics":1024,"Sockets":1024,"DebugChip":1024,"Board":2048,"Wall":1024,"Monitor":1024,"Keyboard":2048,"Meter":2048,"Solder":1024,"Drawers":2048,"Extras":1024,"Headers":1024,"Chip":1024}
def bake_all(obs,outdir):
    gpu(); s=bpy.context.scene; s.render.bake.margin=6; s.render.bake.use_clear=True
    os.makedirs(outdir,exist_ok=True); info={}
    todo=[o for o in obs if o.name not in FLAT]
    for o in todo:
        for m in o.data.materials:
            if m.name not in info: info[m.name]=surface(m)
    for o in todo:
        for x in obs: x.hide_render = (x.name.startswith("UsbCable") and x!=o)
        bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
        if not o.name.startswith("PcbTop"):
            while o.data.uv_layers: o.data.uv_layers.remove(o.data.uv_layers[0])
            o.data.uv_layers.new(name="UVMap"); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
            bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.0015,scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT')
        z=SIZE.get(o.name,512); imgs={}
        for ch in("color","orm","normal"):
            im=bpy.data.images.new(f"{o.name}_{ch}",z,z,alpha=False,float_buffer=False)
            if ch!="color": im.colorspace_settings.name="Non-Color"
            for m in o.data.materials:
                i=info[m.name]; nt=i['nt']; t=nt.nodes.new("ShaderNodeTexImage"); t.image=im; nt.nodes.active=t
                for q in nt.nodes: q.select=False
                t.select=True; nt.nodes.active=t
                nt.links.new(i['bsdf'] if ch=="normal" else i[ch],i['out'])
            s.cycles.samples=24 if ch=="color" else 4
            bpy.ops.object.bake(type='NORMAL' if ch=="normal" else 'EMIT')
            im.filepath_raw=os.path.join(outdir,f"{o.name}_{ch}.png"); im.file_format='PNG'; im.save(); imgs[ch]=im
            a=np.empty(z*z*4,'f'); im.pixels.foreach_get(a); assert ch=='orm' or a.reshape(-1,4)[:,:3].max()>.02,('BLANK',o.name,ch)
        o["imgs"]=1; info["_"+o.name]=imgs; print("BAKED",o.name,z,flush=True)
    for x in obs: x.hide_render=False
    for o in todo:
        im=info["_"+o.name]; m=bpy.data.materials.new(o.name+"_Mat"); m.use_nodes=True; nt=m.node_tree; b=nt.nodes["Principled BSDF"]; T={}
        for ch in im: t=nt.nodes.new("ShaderNodeTexImage"); t.image=im[ch]; T[ch]=t
        nt.links.new(T["color"].outputs[0],b.inputs["Base Color"]); sp=nt.nodes.new("ShaderNodeSeparateColor"); nt.links.new(T["orm"].outputs[0],sp.inputs[0]); nt.links.new(sp.outputs[1],b.inputs["Roughness"]); nt.links.new(sp.outputs[2],b.inputs["Metallic"])
        nm=nt.nodes.new("ShaderNodeNormalMap"); nt.links.new(T["normal"].outputs[0],nm.inputs[1]); nt.links.new(nm.outputs[0],b.inputs["Normal"])
        o.data.materials.clear(); o.data.materials.append(m)
        for p in o.data.polygons: p.material_index=0
def export(path,obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_apply=True,export_yup=True,export_image_format='JPEG',export_image_quality=90)
    print("SIZE",path,os.path.getsize(path)/1e6,"MB")

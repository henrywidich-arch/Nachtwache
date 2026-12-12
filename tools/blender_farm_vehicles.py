import bpy,sys,os,math
from mathutils import Vector,Matrix
out=sys.argv[-1]; src=r"E:\Games\Neuer Ordner\nachtwache"
def load(f):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(src,f))
    o=[x for x in bpy.data.objects if x.type=='MESH'][0]
    o.parent=None; return o
def fit(o,M,scale):
    o.data.transform(Matrix.Scale(scale,4)@M@o.matrix_world); o.matrix_world=Matrix()
    c=[v.co for v in o.data.vertices]
    lo=Vector([min(v[i] for v in c) for i in range(3)]);hi=Vector([max(v[i] for v in c) for i in range(3)])
    o.data.transform(Matrix.Translation((-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z))); print("SIZE",hi-lo)
def export(o,name):
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
    bpy.ops.export_scene.gltf(filepath=os.path.join(out,name+".glb"),export_format='GLB',use_selection=True,export_image_format='JPEG',export_jpeg_quality=92,export_animations=False)
# tractor: bonnet -x -> +y (Godot -z)
o=load("Meshy_AI_Rusty_Red_Workhorse_20261212_texture.glb")
fit(o,Matrix.Rotation(-math.pi/2,4,'Z'),1.95); o.name=o.data.name="Tractor"; o.data.materials[0].name="Tractor"; export(o,"farm_tractor")
# tank
h=load("Meshy_AI_Rusty_Diesel_Tank_20261212_texture.glb"); fit(h,Matrix(),1.65); h.name="High"
s=bpy.context.scene; s.render.engine='CYCLES'; s.cycles.samples=8
try:
    p=bpy.context.preferences.addons['cycles'].preferences;p.compute_device_type='CUDA';p.get_devices()
    for d in p.devices:d.use=True
    s.cycles.device='GPU'
except Exception as e: print("GPU",e)
m=h.data.materials[0]; nt=m.node_tree; b=[n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'][0]
outn=[n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'][0]
col=b.inputs['Base Color'].links[0].from_socket; rough=b.inputs['Roughness'].links[0].from_socket; met=b.inputs['Metallic'].links[0].from_socket
em=nt.nodes.new('ShaderNodeEmission')
def emit(sock): nt.links.new(sock,em.inputs['Color']); nt.links.new(em.outputs[0],outn.inputs['Surface'])
# front picture of the base colour, turned round onto the back, where the lettering is mirrored
emit(col); s.view_settings.view_transform='Standard'
W=3.4; cam=bpy.data.objects.new("c",bpy.data.cameras.new("c"));s.collection.objects.link(cam);s.camera=cam
cam.data.type='ORTHO';cam.data.ortho_scale=W;cam.location=(0,-5,1.2);cam.rotation_euler=(math.pi/2,0,0)
s.render.resolution_x=s.render.resolution_y=2048;s.render.image_settings.file_format='PNG';fronts=[]
for n_,so in (("col",col),("rough",rough),("met",met)):
    emit(so);s.render.filepath=os.path.join(out,"front_"+n_+".png");bpy.ops.render.render(write_still=True);fronts.append((so,bpy.data.images.load(s.render.filepath)))
L=nt.links;N=nt.nodes.new
TX=-0.15;TZ=1.315
geo=N('ShaderNodeNewGeometry');sep=N('ShaderNodeSeparateXYZ');L.new(geo.outputs['Position'],sep.inputs[0])
def mth(op,a,bv):
    n=N('ShaderNodeMath');n.operation=op
    for i,v in enumerate((a,bv)):
        if isinstance(v,(int,float)):n.inputs[i].default_value=v
        else:L.new(v,n.inputs[i])
    return n.outputs[0]
x,y,z=sep.outputs
u=mth('ADD',mth('DIVIDE',mth('SUBTRACT',2*TX,x),W),.5); v=mth('ADD',mth('DIVIDE',mth('SUBTRACT',z,1.2),W),.5)
cb=N('ShaderNodeCombineXYZ');L.new(u,cb.inputs[0]);L.new(v,cb.inputs[1])
def edge(d,r,f):  # 1 inside r, falls to 0 over f
    c=mth('DIVIDE',mth('SUBTRACT',r,mth('ABSOLUTE',d,0)),f);n=N('ShaderNodeClamp');L.new(c,n.inputs[0]);return n.outputs[0]
mask=mth('MULTIPLY',mth('MULTIPLY',edge(mth('SUBTRACT',x,TX),.56,.08),edge(mth('SUBTRACT',z,TZ),.2,.05)),mth('GREATER_THAN',y,.1))
def turned(so,img):
    t=N('ShaderNodeTexImage');t.image=img;L.new(cb.outputs[0],t.inputs[0])
    mix=N('ShaderNodeMix');mix.data_type='RGBA';L.new(mask,mix.inputs[0]);L.new(so,mix.inputs[6]);L.new(t.outputs[0],mix.inputs[7]);return mix.outputs[2]
fixed,rough,met=[turned(*f) for f in fronts]
# low
l=h.copy();l.data=h.data.copy();l.name="Tank";s.collection.objects.link(l)
import bmesh
bm=bmesh.new();bm.from_mesh(l.data);bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5);bm.to_mesh(l.data);bm.free()
bpy.ops.object.select_all(action='DESELECT');l.select_set(True);bpy.context.view_layer.objects.active=l
if l.data.has_custom_normals: bpy.ops.mesh.customdata_custom_splitnormals_clear()
d=l.modifiers.new("d",'DECIMATE');d.ratio=14000/len(l.data.polygons);bpy.ops.object.modifier_apply(modifier="d")
while l.data.uv_layers:l.data.uv_layers.remove(l.data.uv_layers[0])
l.data.uv_layers.new(name="UVMap")
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=.003);bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
print("LOW",len(l.data.polygons))
lm=bpy.data.materials.new("Tank");lm.use_nodes=True;l.data.materials.clear();l.data.materials.append(lm);ln=lm.node_tree
def bake(name,kind,sock,color):
    im=bpy.data.images.new(name,2048,2048);im.colorspace_settings.name='sRGB' if color else 'Non-Color'
    n=ln.nodes.new('ShaderNodeTexImage');n.image=im
    for k in ln.nodes:k.select=False
    n.select=True;ln.nodes.active=n
    if sock:emit(sock)
    else:L.new(b.outputs[0],outn.inputs['Surface'])
    bpy.ops.object.select_all(action='DESELECT');h.select_set(True);l.select_set(True);bpy.context.view_layer.objects.active=l
    bpy.ops.object.bake(type=kind,use_selected_to_active=True,cage_extrusion=.02,max_ray_distance=.05,margin=8)
    return n,im
nc,ic=bake("tank_base",'EMIT',fixed,True)
nn,_=bake("tank_normal",'NORMAL',None,False)
_,ir=bake("r",'EMIT',rough,False);_,imt=bake("m",'EMIT',met,False)
import numpy as np
a=np.empty(2048*2048*4,np.float32);c=a.copy();ir.pixels.foreach_get(a);imt.pixels.foreach_get(c)
o=np.ones_like(a);o[1::4]=a[0::4];o[2::4]=c[0::4]
orm=bpy.data.images.new("tank_orm",2048,2048);orm.colorspace_settings.name='Non-Color';orm.pixels.foreach_set(o);orm.pack()
lb=[n for n in ln.nodes if n.type=='BSDF_PRINCIPLED'][0];LL=ln.links
LL.new(nc.outputs[0],lb.inputs['Base Color'])
nm=ln.nodes.new('ShaderNodeNormalMap');LL.new(nn.outputs[0],nm.inputs['Color']);LL.new(nm.outputs[0],lb.inputs['Normal'])
no=ln.nodes.new('ShaderNodeTexImage');no.image=orm;sc=ln.nodes.new('ShaderNodeSeparateColor');LL.new(no.outputs[0],sc.inputs[0]);LL.new(sc.outputs[1],lb.inputs['Roughness']);LL.new(sc.outputs[2],lb.inputs['Metallic'])
bpy.data.objects.remove(h)
export(l,"farm_diesel_tank")
w=bpy.data.worlds.new("w");s.world=w;w.use_nodes=True;w.node_tree.nodes["Background"].inputs[1].default_value=2
s.render.resolution_x=1000;s.render.resolution_y=750;s.cycles.samples=32
su=bpy.data.objects.new("l",bpy.data.lights.new("l","SUN"));su.data.energy=3;su.rotation_euler=(.7,.3,.5);s.collection.objects.link(su)
cam.data.type='PERSP'
for n,dr in (("a",(.6,-1,.4)),("b",(-.6,1,.4)),("c",(0,1,.05)),("d",(-1,-.6,.6))):
    dr=Vector(dr).normalized();cam.location=Vector((0,0,1.1))+dr*5;cam.rotation_euler=(-dr).to_track_quat('-Z','Y').to_euler()
    s.render.filepath=os.path.join(out,"low_"+n+".png");bpy.ops.render.render(write_still=True)

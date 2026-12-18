"""Fictional Midnight Seven game art. Visual shell only, in existing animation space."""
import bpy, sys, math
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
def paint(name, rgb, rough, metallic):
    m = bpy.data.materials.new(name)
    m.use_nodes=True
    shader=m.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=(*rgb,1)
    shader.inputs['Metallic'].default_value=metallic
    shader.inputs['Roughness'].default_value=rough
    m.diffuse_color = (*rgb,1)
    m.metallic=metallic
    m.roughness=rough
    return m
ink=paint('Ink',(0.026,0.033,0.045),.52,.32)
shell=paint('Slate',(0.118,0.156,0.188),.36,.52)
edge=paint('Titan',(0.27,0.34,0.38),.32,.68)
soft=paint('Weave',(0.046,0.054,0.06),.76,.04)
gold=paint('Amber',(0.98,0.352,0.032),.34,.4)
black=paint('Obsidian',(.008,.012,.017),.58,.1)
aqua=paint('Ice',(.12,.78,.85),.21,.25)
parts=[]
def prism(poly,width,mat,bevel=1,x=0):
    # Stylized extruded facets in the game's art coordinates.
    pts=[(s*.001,u*.001,v*.001) for s in (x-width/2,x+width/2) for u,v in poly]
    n=len(poly)
    faces=[tuple(range(n-1,-1,-1)),tuple(range(n,n*2))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)]
    mesh=bpy.data.meshes.new(mat.name)
    mesh.from_pydata(pts,[],faces)
    mesh.materials.append(mat)
    obj=bpy.data.objects.new(mat.name,mesh)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    b=obj.modifiers.new('Soft chamfer','BEVEL')
    b.width=bevel*.001
    b.segments=3
    b.harden_normals=True
    bpy.ops.object.modifier_apply(modifier=b.name)
    parts.append(obj)
    obj.select_set(False)
def strip(u,v,l,h,w,mat,b=1,x=0,k=0):
    prism([(u,v),(u+l,v),(u+l+k,v+h),(u+k,v+h)],w,mat,b,x)
def join(name):
    for o in parts:o.select_set(True)
    bpy.context.view_layer.objects.active=parts[0]
    bpy.ops.object.join()
    parts[0].name=name
    parts[0].select_set(False)
    parts.clear()
prism([(-218,36),(-194,28),(-152,94),(-70,92),(-83,144),(-197,146),(-218,139)],31,ink,5)
prism([(-220,34),(-207,30),(-200,42),(-200,146),(-219,143)],39,soft,3)
prism([(-191,58),(-167,99),(-102,105),(-90,133),(-188,131)],35,shell,3)
strip(-183,112,81,7,37,black,1,k=4)
strip(-188,93,26,4,38,gold,.8,k=3)
prism([(-96,85),(-66,70),(145,71),(173,84),(243,87),(266,107),(260,153),(227,174),(-73,173),(-98,152)],53,ink,5)
prism([(-100,124),(-77,164),(231,164),(255,145),(244,125),(114,123),(91,108),(-71,108)],61,shell,4)
prism([(-97,128),(-71,160),(63,160),(39,127)],65,ink,2.4)
prism([(62,129),(87,159),(223,159),(246,141),(228,128)],64,soft,2.8)
strip(-72,168,297,9,38,black,2)
for i in range(19):strip(-69+15.4*i,175,10,6,40,shell,.9)
for i in range(7):strip(118+15*i,134,8,19,66,black,1,k=9)
strip(44,125,8,37,67,gold,.8,k=28)
strip(57,125,3,37,67,edge,.6,k=28)
strip(-62,114,142,4,62,edge,.8)
strip(95,112,139,5,62,ink,.9,k=6)
strip(121,113,67,2.5,63,aqua,.5)
prism([(-101,100),(-85,89),(-52,92),(-38,115),(-69,156),(-96,151)],66,ink,3)
for i in range(3):strip(-87+i*7,105,3,19,68,edge,.6,k=8)
for side in [-1,1]:
    for u,v in [(-77,142),(10,143),(109,104),(232,98)]:
        for r,mat,x in [(5,edge,33),(3,black,34)]:
            prism([(u+math.cos(i*math.pi/4)*r,v+math.sin(i*math.pi/4)*r) for i in range(8)],2.2,mat,.4,x*side)
    for i in range(3):
        strip(-39+i*8,137,5,13,1.8,gold if i==0 else edge,.4,33*side,k=6)
prism([(246,103),(285,103),(308,109),(314,139),(295,145),(246,145)],36,ink,3)
for i in range(3):strip(268+i*12,105,6,38,38,shell,1,k=3)
strip(254,102,7,45,43,gold,1,k=3)
for u,v,slant,length in [(-38,-31,10,121),(193,-7,4,103)]:
    w=61 if v< -10 else 38
    strip(u,v,w,length,34,soft,5,k=slant)
    for i in range(7):
        strip(u+5+i*slant*.09,v+8+i*9,w-8,3,36,ink,.7,k=2)
    strip(u-2,v,w+5,9,37,ink,2)
prism([(36,71),(63,46),(126,46),(139,75),(132,77),(119,54),(65,54),(42,79)],18,ink,2)
prism([(175,74),(187,87),(248,91),(243,71)],48,shell,2)
strip(179,79,62,3,49,gold,.5)
join('Body')
strip(-38,-45,72,16,39,ink,3)
strip(-36,-41,67,3,40,gold,.7)
join('Magazine')
bpy.ops.export_scene.gltf(filepath=sys.argv[-1],export_format='GLB',export_yup=True,export_animations=False)

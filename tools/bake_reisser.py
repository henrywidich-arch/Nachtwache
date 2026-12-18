"""Blender 5.1 background bake: editable control curves, Godot metre-space samples."""
from pathlib import Path
import bpy, sys
from mathutils import Vector

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps = 30
# Coordinates are authored in game space. Body offset, torso pitch/yaw/roll,
# left wrist, right wrist, neck rotation, wrist flex L/R and elbow flare.
rest = [(0,0,0),(-.15,0,0),(-1.02,1.20,-.51),(1.02,1.74,-.51),(-.10,0,-.25),(0,0,0)]
walk = {
0:[(0,-.09,-.13),(-.19,.17,-.02),(-1.08,1.41,.18),(1.12,1.95,-1.18),(-.06,-.12,-.15),(-.16,.22,.02)],
5:[(-.13,-.02,-.16),(-.23,.12,.075),(-1.12,1.25,.04),(1.11,1.79,-1.08),(-.02,-.09,-.22),(-.22,.13,.06)],
10:[(-.155,.07,-.09),(-.16,-.02,.08),(-1.18,1.15,-.44),(1.13,1.68,-.60),(-.09,.03,-.21),(-.05,-.09,.09)],
15:[(-.06,-.025,-.13),(-.18,-.15,.025),(-1.09,1.30,-1.04),(1.08,1.86,.01),(-.05,.12,-.14),(.12,-.23,.05)],
18:[(0,-.10,-.16),(-.21,-.19,.01),(-1.06,1.43,-1.17),(1.12,1.97,.16),(-.04,.15,-.16),(.18,-.16,.03)],
23:[(.115,-.04,-.18),(-.24,-.11,-.06),(-1.13,1.28,-1.01),(1.17,1.83,.08),(-.03,.095,-.21),(.11,-.2,.06)],
28:[(.14,.04,-.11),(-.175,.04,-.075),(-1.15,1.17,-.41),(1.18,1.69,-.54),(-.08,-.03,-.26),(-.09,-.06,.08)],
33:[(.07,-.04,-.125),(-.18,.15,-.04),(-1.08,1.3,.03),(1.09,1.86,-1.05),(-.08,-.11,-.2),(-.17,.08,.04)]}
walk[36]=walk[0]
rake = {0:rest,
6:[(.14,-.12,.08),(-.21,-.33,-.12),(-.84,1.47,-1.2),(1.77,2.25,.35),(-.1,.24,-.16),(.26,-.32,.16)],
10:[(.21,-.21,.16),(-.25,-.56,-.17),(-.71,1.69,-1.35),(2.32,2.96,.28),(-.12,.48,-.07),(.31,-.42,.25)],
13:[(.12,-.36,-.18),(-.4,-.14,-.22),(-1.22,1.62,-.69),(2.08,2.37,-1.58),(.04,.23,-.04),(.09,.04,.12)],
16:[(-.1,-.56,-.57),(-.55,.47,-.15),(-1.64,1.62,.26),(0,1.54,-2.14),(.12,-.21,-.05),(-.19,.66,.01)],
19:[(-.28,-.48,-.51),(-.5,.68,.015),(-1.69,1.48,.37),(-1.18,1.14,-1.48),(.15,-.49,-.13),(-.21,.79,.05)],
24:[(-.24,-.3,-.25),(-.39,.42,.12),(-1.48,1.37,.11),(-.49,1.07,-.99),(.05,-.25,-.24),(-.16,.37,.09)],
30:[(-.06,-.1,-.08),(-.23,.08,.04),(-1.15,1.17,-.46),(.82,1.4,-.63),(-.07,-.07,-.29),(-.04,.1,.06)],35:rest}
grip={0:rest,
6:[(-.08,-.22,.15),(-.25,.12,.08),(-1.48,1.45,-.08),(1.25,1.73,.02),(.13,-.1,-.23),(-.2,-.25,.16)],
14:[(.09,-.14,.11),(-.07,-.16,-.1),(-1.67,3.8,-.4),(1.94,2.95,-.22),(.08,.14,-.1),(.08,-.11,.29)],
21:[(.04,.035,-.04),(-.11,-.11,-.06),(-1.16,4.59,-.76),(1.47,5.09,-.56),(.01,.06,-.08),(.52,.27,.54)],
26:[(0,.01,-.21),(-.26,.04,0),(-1.15,4.59,-.77),(1.15,5.37,-.77),(-.03,-.03,-.12),(.53,.53,.58)],
31:[(-.045,-.06,-.29),(-.35,.04,.03),(-1.15,4.59,-.77),(1.15,5.37,-.77),(-.14,-.04,-.19),(.53,.53,.57)],
36:[(.03,-.2,.035),(-.16,-.04,-.06),(-1.19,4.38,-.62),(1.15,5.25,-.73),(-.2,.03,-.2),(.55,.53,.55)],
41:[(.13,-.31,.28),(.02,-.23,-.14),(-1.61,3.27,-.18),(1.51,4.61,-.32),(-.19,.14,-.26),(.41,.44,.33)],
49:[(.07,-.18,.14),(-.06,.08,-.03),(-1.43,1.63,.19),(1.67,2.32,-.05),(-.13,-.06,-.3),(-.2,.14,.12)],
56:[(-.03,-.035,-.06),(-.22,.04,.04),(-1.04,1.23,-.65),(1.14,1.68,-.71),(-.03,-.02,-.27),(.06,-.07,.03)],62:rest}

def xyz(p):
    x,y,z=p
    return (x,-z,y)

def control(name, pos=(0,0,0), parent=None):
    obj=bpy.data.objects.new(name,None)
    scene.collection.objects.link(obj)
    obj.parent=parent
    obj.location=xyz(pos)
    obj.empty_display_type='SPHERE'
    obj.empty_display_size=.15
    return obj

chest=control('Rib cage')
head=control('Skull',(0,.12,-.565),chest)
left=control('Left claw')
right=control('Right claw')
flex=control('Curl and flare')
for s,hand in [(-1,left),(1,right)]:
    shoulder=control('Shoulder',(.82*s,.16*s,0),chest)
    bpy.ops.mesh.primitive_cylinder_add(vertices=10,radius=.11,depth=1)
    link=bpy.context.object
    for v in link.data.vertices:
        v.co.z+=.5
    link.parent=shoulder
    length=link.constraints.new('STRETCH_TO')
    length.target=hand
    length.rest_length=1
    # Draw a guide between both controls along the constraint's local Y.
    for v in link.data.vertices:
        v.co.y,v.co.z=v.co.z,-v.co.y

tracks=[(chest,'location'),(chest,'rotation_euler'),(left,'location'),(right,'location'),(head,'rotation_euler'),(flex,'location')]
output=['# Baked in Blender by tools/bake_reisser.py. Six vectors per frame.','extends RefCounted']
for label,start,keys in [('WALK',1,walk),('RAKE',50,rake),('GRIP',100,grip)]:
    scene.timeline_markers.new(label,frame=start)
    for t,pose in keys.items():
        for j,((obj,prop),value) in enumerate(zip(tracks,pose)):
            v=Vector(xyz(value))
            if j==0:
                v.z+=4.52
            setattr(obj,prop,v)
            obj.keyframe_insert(data_path=prop,frame=start+t)
    output.append('const '+label+' := [')
    for t in range(max(keys)+1):
        scene.frame_set(start+t)
        values=[]
        for j,(obj,prop) in enumerate(tracks):
            x,y,z=getattr(obj,prop)
            values.append('Vector3(%.5f,%.5f,%.5f)'%(x,z-4.52 if j==0 else z,-y))
        output.append('\t'+','.join(values)+',')
    output.append(']')
scene.frame_end=162
scene.frame_set(1)
bpy.ops.wm.save_as_mainfile(filepath=sys.argv[-1])
Path(sys.argv[-1]).with_name('reisser_motion.gd').write_bytes(('\n'.join(output)+'\n').encode())

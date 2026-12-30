"""Original Sakura Post unpowered kick scooter, Blender 4.3+.
Coordinates supplied in Godot meters: X right, Y up, +Z forward.
Run: blender -b -t 2 --python tools/generate_scooter.py
"""
from pathlib import Path
from math import sin, cos, pi
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "vehicles"
OUT.mkdir(parents=True, exist_ok=True)
SOURCE = ROOT / "art_source" / "vehicles"
SOURCE.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
for mesh in bpy.data.meshes[:]:
    if mesh.users == 0: bpy.data.meshes.remove(mesh)
for mat in bpy.data.materials[:]:
    if mat.users == 0: bpy.data.materials.remove(mat)

def xyz(p):
    x,y,z=p
    return Vector((x,-z,y))

def material(name, color, roughness, metal=0.0, emission=0.0):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*color,1)
    m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Metallic'].default_value=metal
    p.inputs['Roughness'].default_value=roughness
    if emission:
        p.inputs['Emission Color'].default_value=(*color,1)
        p.inputs['Emission Strength'].default_value=emission
    return m

rose=material("Sakura lacquer",(.76,.265,.36),.29,.18)
cream=material("Warm ivory lacquer",(.92,.84,.67),.32,.08)
teal=material("Midnight teal upholstery",(.025,.10,.13),.64,.05)
rubber=material("Rubber tires",(.024,.027,.032),.79)
rubber_edge=material("Tire sidewall",(.049,.055,.064),.76)
chrome=material("Brushed satin metal",(.59,.69,.73),.28,.78)
gold=material("Rose gold",(.76,.49,.30),.31,.72)
lamp=material("Warm headlamp", (1.0,.88,.64),.23,.0,1.1)
tail=material("Tail lens",(.86,.075,.12),.28,.1,.6)
indicator=material("Amber turn lens",(1.,.47,.06),.30,.05,.45)
plate=material("Postal branding dark",(.038,.14,.18),.5)
mirror_mat=material("Mirror",(.55,.76,.85),.12,.90)

def keep(o, name, mat=None, parent=None, smooth=False):
    o.name=name
    if mat: o.data.materials.append(mat)
    if smooth and o.type=='MESH':
        for p in o.data.polygons:p.use_smooth=True
    if parent:
        bpy.context.view_layer.update()
        world=o.matrix_world.copy()
        o.parent=parent
        o.matrix_world=world
        bpy.context.view_layer.update()
    return o

def empty(name,p,parent=None):
    o=bpy.data.objects.new(name,None)
    bpy.context.collection.objects.link(o)
    o.location=xyz(p)
    return keep(o,name,parent=parent)

def ell(name,p,size,mat,parent, seg=32,rings=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=rings,location=xyz(p),radius=1)
    o=bpy.context.object
    o.scale=(size[0]/2,size[2]/2,size[1]/2)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return keep(o,name,mat,parent,True)

def box(name,p,size,mat,parent,bevel=.035):
    bpy.ops.mesh.primitive_cube_add(size=1,location=xyz(p))
    o=bpy.context.object
    o.scale=(size[0],size[2],size[1])
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel:
        b=o.modifiers.new("Soft manufactured edges","BEVEL")
        b.width=bevel;b.segments=3;b.limit_method='ANGLE'
        n=o.modifiers.new("Weighted face normals","WEIGHTED_NORMAL")
        n.keep_sharp=True;n.weight=50
    return keep(o,name,mat,parent,False)

def rod(name,a,b,r,mat,parent,segments=20):
    va,vb=xyz(a),xyz(b)
    delta=vb-va
    bpy.ops.mesh.primitive_cylinder_add(vertices=segments,radius=r,depth=delta.length,location=(va+vb)/2)
    o=bpy.context.object
    o.rotation_euler=delta.to_track_quat('Z','Y').to_euler()
    return keep(o,name,mat,parent,True)

def torus(name,p,major,minor,mat,parent,width_scale=1):
    bpy.ops.mesh.primitive_torus_add(major_segments=48,minor_segments=12,location=xyz(p),major_radius=major,minor_radius=minor)
    o=bpy.context.object
    # Torus normal Blender Z -> world X; wheel spins around Godot X.
    o.rotation_euler[1]=pi/2
    o.scale=(1,1,width_scale)
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    return keep(o,name,mat,parent,True)

def arch(name,center,radius,width,mat,parent,lo=-1.24,hi=1.24,thick=.024):
    cx,cy,cz=center;verts=[];faces=[]
    sections=22
    for i in range(sections+1):
        a=lo+(hi-lo)*i/sections
        for x,r in [(-width/2,radius),(width/2,radius),(-width/2,radius-thick),(width/2,radius-thick)]:
            verts.append(tuple(xyz((cx+x,cy+r*cos(a),cz+r*sin(a)))))
    for i in range(sections):
        a=i*4;b=(i+1)*4
        faces.extend([(a,a+1,b+1,b),(a+2,b+2,b+3,a+3),(a,b,b+2,a+2),(a+1,a+3,b+3,b+1)])
    faces.extend([(0,2,3,1),(sections*4,sections*4+1,sections*4+3,sections*4+2)])
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o)
    return keep(o,name,mat,parent,True)

root=empty("ScooterRoot",(0,0,0))
front=empty("FrontSteer",(0,.13,.57),root)
front_roll=empty("WheelFrontRoll",(0,.13,.57),front)
rear_roll=empty("WheelRearRoll",(0,.13,-.55),root)
def wheel(prefix,center,parent):
    x,y,z=center
    torus(prefix+" tire",center,.109,.021,rubber,parent,1.32)
    for sign in (-1,1):
        torus(prefix+" sidewall",(sign*.022,y,z),.108,.009,rubber_edge,parent,.58)
        torus(prefix+" rim",(sign*.018,y,z),.077,.012,cream,parent,.62)
    rod(prefix+" axle",(-.046,y,z),(.046,y,z),.019,chrome,parent)
    for k in range(8):
        a=k*pi/4
        rod(prefix+" satin spoke "+str(k),(0,y+.018*cos(a),z+.018*sin(a)),(0,y+.078*cos(a),z+.078*sin(a)),.006,chrome,parent,12)
    ell(prefix+" hub",(0,y,z),(.066,.047,.047),gold,parent)
wheel("Front",(0,.13,.57),front_roll)
wheel("Rear",(0,.13,-.55),rear_roll)
arch("Front ivory splash fender",(0,.13,.57),.143,.091,cream,front,lo=-.65,hi=1.05,thick=.013)
arch("Rear sprung foot brake",(0,.13,-.55),.150,.103,rose,root,lo=-1.00,hi=.95,thick=.017)
# Narrow kick-platform, no motor, seat or fairing.
box("CNC alloy narrow footboard",(0,.102,-.015),(.248,.051,.83),rose,root,.012)
box("Black riding grip",(0,.132,-.015),(.216,.015,.765),teal,root,.006)
for k in range(12):
    box("Anti-slip rib "+str(k),(0,.141,-.34+k*.059),(.207,.006,.012),rubber_edge,root,.002)
for sign in (-1,1):
    rod("Ivory deck bead "+str(sign),(sign*.117,.114,-.386),(sign*.117,.114,.37),.006,cream,root,12)
    rod("Rear dropout "+str(sign),(sign*.055,.13,-.55),(sign*.082,.105,-.37),.020,chrome,root)
    rod("Front fork "+str(sign),(sign*.049,.13,.57),(sign*.026,.34,.535),.014,chrome,front)
# Front folding knuckle with exposed collar and fasteners.
rod("Curved front neck",(0,.109,.36),(0,.33,.54),.029,rose,root)
box("Folding hinge block",(0,.289,.519),(.089,.081,.076),chrome,root,.008)
rod("Hinge axle",(-.050,.29,.52),(.050,.29,.52),.012,gold,root,12)
# The standing courier's grips are at world (±.25,1.216,.373).
rod("Telescoping lower steering mast",(0,.32,.54),(0,.74,.46),.025,rose,front)
rod("Telescoping upper steering mast",(0,.73,.46),(0,1.216,.373),.018,chrome,front)
rod("Steering clamp", (0,.70,.469),(0,.76,.456),.029,teal,front)
rod("Height adjustment bolt",(-.033,.73,.462),(.033,.73,.462),.008,gold,front,12)
rod("T bar straight",(-.27,1.216,.373),(.27,1.216,.373),.014,chrome,front)
for sign in (-1,1):
    rod("Soft ribbed grip "+str(sign),(sign*.184,1.216,.373),(sign*.293,1.216,.373),.023,teal,front,24)
    for k in range(5):
        rod("Grip molded rib "+str(sign)+str(k),(sign*(.194+k*.020),1.216,.373),(sign*(.198+k*.020),1.216,.373),.024,rubber_edge,front,16)
    rod("Endcap "+str(sign),(sign*.289,1.216,.373),(sign*.300,1.216,.373),.023,gold,front,16)
# Bell and rear reflectors, original postal embellishment and manual brake.
# Real two-piece saddle collar around bar and short upright bracket supporting bell.
rod('Bell bar clamp',(-.139,1.216,.373),(-.111,1.216,.373),.022,teal,front,20)
rod('Bell upright mounting bracket',(-.125,1.224,.373),(-.125,1.249,.373),.010,chrome,front,16)
rod('Bell clamp screw',(-.141,1.220,.373),(-.143,1.220,.398),.006,gold,front,12)
ell("Brass bell",(-.125,1.264,.373),(.051,.039,.051),gold,front,24,12)
rod("Bell lever",(-.12,1.256,.393),(-.165,1.268,.41),.006,chrome,front,12)
box("Rear safety reflector",(0,.225,-.695),(.073,.032,.015),tail,root,.003)
box("Front safety reflector",(0,.50,.51),(.047,.066,.015),cream,front,.004)
for k in range(5):
    a=k*2*pi/5
    ell("Raised postal blossom petal "+str(k),(.035*cos(a),.631+.035*sin(a),.504),(.037,.043,.012),cream,front,16,8)
ell("Raised postal blossom heart",(0,.631,.51),(.020,.020,.012),gold,front,16,8)
# Export model and editable source, with no camera/light/default objects.
# Preserve detailed editable pieces in .blend, then merge render geometry by
# material and moving-part parent for Android. Steering/wheel pivots are kept.
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE/"sakura_scooter.blend"),compress=True)
batches={}
for obj in list(bpy.context.scene.objects):
    if obj.type!="MESH": continue
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True); bpy.context.view_layer.objects.active=obj
    for mod in list(obj.modifiers):
        try: bpy.ops.object.modifier_apply(modifier=mod.name)
        except RuntimeError: pass
    key=(obj.parent.name if obj.parent else "",obj.data.materials[0].name)
    batches.setdefault(key,[]).append(obj)
for (parent_name,mat_name),pieces in batches.items():
    bpy.ops.object.select_all(action='DESELECT')
    for obj in pieces: obj.select_set(True)
    bpy.context.view_layer.objects.active=pieces[0]
    if len(pieces)>1: bpy.ops.object.join()
    bpy.context.object.name=parent_name+"_"+mat_name
bpy.ops.export_scene.gltf(filepath=str(OUT/"sakura_scooter.glb"),export_format="GLB",export_yup=True,export_apply=True,export_animations=False,export_materials="EXPORT")
print("SCOOTER_READY",OUT/"sakura_scooter.glb")

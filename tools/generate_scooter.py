"""Original Sakura Post electric courier scooter, Blender 4.3+.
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
front=empty("FrontSteer",(0,.31,.69),root)
front_roll=empty("WheelFrontRoll",(0,.31,.69),front)
rear_roll=empty("WheelRearRoll",(0,.31,-.65),root)
def wheel(prefix,center,parent):
    x,y,z=center
    torus(prefix+" tire",center,.245,.066,rubber,parent,1.20)
    for sign in (-1,1):
        torus(prefix+" sidewall",(sign*.052,y,z),.244,.015,rubber_edge,parent,.58)
        torus(prefix+" ivory rim",(sign*.043,y,z),.19,.023,cream,parent,.75)
    rod(prefix+" axle",(-.085,y,z),(.085,y,z),.068,chrome,parent)
    rod(prefix+" disc",(-.080,y,z),(-.06,y,z),.116,chrome,parent)
    for k in range(6):
        a=k*pi/3
        rod(prefix+" satin spoke "+str(k),(0,y+.051*cos(a),z+.051*sin(a)),(0,y+.176*cos(a),z+.176*sin(a)),.014,chrome,parent,12)
    ell(prefix+" hub cap",(0,y,z),(.19,.145,.145),gold,parent)
wheel("Front",(0,.31,.69),front_roll)
wheel("Rear",(0,.31,-.65),rear_roll)
arch("Front ivory fender",(0,.31,.69),.344,.235,cream,front)
arch("Rear rose fender",(0,.31,-.65),.344,.255,rose,root)
# Smooth retro scooter chassis, step-through deck and upholstery
ell("Rear streamlined lacquer", (0,.58,-.44),(.65,.58,.96),rose,root,48,24)
ell("Rear ivory inlay", (0,.68,-.45),(.61,.24,.92),cream,root)
box("Low floor pan",(0,.275,.16),(.54,.10,.82),teal,root,.043)
box("Ivory sill",(0,.225,.16),(.56,.08,.82),cream,root,.034)
for side in (-1,1):
    rod("Gold foot rail "+str(side),(side*.254,.29,-.17),(side*.254,.29,.45),.013,gold,root,12)
    for k in range(5):
        box("Deck traction "+str(side)+str(k),(side*.12,.331,-.15+k*.12),(.19,.013,.04),rubber_edge,root,.006)
ell("Front rounded rose fairing",(0,.77,.52),(.52,.78,.40),rose,root,48,24)
ell("Ivory front apron",(0,.79,.675),(.43,.62,.15),cream,root,40,20)
box("Sculpted seat frame",(0,.80,-.17),(.48,.11,.59),rose,root,.05)
box("Teal upholstered seat",(0,.887,-.19),(.47,.092,.58),teal,root,.044)
rod("Seat chrome seam left",(-.215,.88,-.38),(-.215,.88,.02),.009,gold,root,12)
rod("Seat chrome seam right",(.215,.88,-.38),(.215,.88,.02),.009,gold,root,12)
# Front fork and steering assembly, parented so visual steering is real.
for side in (-1,1):
    rod("Fork lower "+str(side),(side*.116,.34,.69),(side*.116,.68,.62),.029,chrome,front)
    rod("Fork shroud "+str(side),(side*.116,.60,.62),(side*.092,.85,.56),.041,teal,front)
rod("Column", (0,.77,.50),(0,1.31,.59),.044,chrome,front)
ell("Speedometer housing",(0,1.335,.60),(.23,.125,.21),teal,front)
ell("Speedometer glass",(0,1.387,.60),(.17,.027,.14),mirror_mat,front)
rod("Handlebar straight",(-.24,1.37,.60),(.24,1.37,.60),.022,chrome,front)
for side in (-1,1):
    rod("Grip "+str(side),(side*.18,1.37,.60),(side*.29,1.37,.60),.041,teal,front,24)
    rod("Brake lever "+str(side),(side*.15,1.365,.645),(side*.26,1.36,.67),.012,chrome,front)
    rod("Mirror stem "+str(side),(side*.22,1.38,.60),(side*.34,1.55,.64),.012,chrome,front)
    ell("Mirror shell "+str(side),(side*.35,1.56,.64),(.19,.12,.05),rose,front)
    ell("Mirror lens "+str(side),(side*.35,1.56,.665),(.154,.091,.018),mirror_mat,front)
ell("Headlamp shell",(0,1.11,.69),(.27,.25,.18),gold,front)
ell("Headlamp lens",(0,1.11,.78),(.215,.196,.055),lamp,front)
for side in (-1,1):
    ell("Turn indicator "+str(side),(side*.21,1.03,.69),(.105,.071,.095),indicator,front)
ell("Rear taillight",(0,.67,-.95),(.25,.105,.075),tail,root)
# Low rear mail carrier; the courier remains visible from chase view.
box("Mail carrier lower shell",(0,.95,-.91),(.52,.37,.44),rose,root,.045)
box("Warm cream carrier lid",(0,1.155,-.91),(.56,.075,.46),cream,root,.032)
box("Carrier dark back badge",(0,.99,-1.14),(.31,.196,.026),plate,root,.012)
# An original raised envelope symbol on the rear carrier.
box("Envelope plate",(0,.99,-1.157),(.23,.135,.012),cream,root,.008)
rod("Envelope left fold",(-.104,1.045,-1.17),(0,.972,-1.17),.005,plate,root,10)
rod("Envelope right fold",(0,.972,-1.17),(.104,1.045,-1.17),.005,plate,root,10)
for side in (-1,1):
    box("Carrier latch "+str(side),(side*.19,1.10,-1.142),(.06,.095,.027),gold,root,.009)
    rod("Rear rack support "+str(side),(side*.23,.68,-.52),(side*.23,.78,-1.01),.023,chrome,root)
# Small side emblem: blossom-like arrangement of five raised petals.
for side in (-1,1):
    for k in range(5):
        a=k*2*pi/5
        ell("Sakura badge petal "+str(side)+"_"+str(k),(side*.304,.65+.038*cos(a),-.39+.038*sin(a)),(.025,.057,.057),cream,root,16,8)
    ell("Sakura badge heart "+str(side),(side*.315,.65,-.39),(.024,.027,.027),gold,root,16,8)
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

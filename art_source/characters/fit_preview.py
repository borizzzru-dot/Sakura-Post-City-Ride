import bpy,os,sys
from mathutils import Vector
W,D=sys.argv[sys.argv.index('--')+1:]
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=os.path.join(W,'sakura_rider.glb'))
hero=[o for o in bpy.context.selected_objects if o.parent is None]
for o in hero:o.location.z+=.94
bpy.ops.import_scene.gltf(filepath=os.path.join(D,'assets/vehicles/sakura_scooter.glb'))
sc=bpy.context.scene
sc.render.engine='CYCLES';sc.cycles.samples=55;sc.cycles.use_denoising=False
sc.world.use_nodes=True;bg=sc.world.node_tree.nodes['Background'];bg.inputs['Color'].default_value=(.32,.43,.48,1);bg.inputs['Strength'].default_value=.75
sc.view_settings.view_transform='AgX';sc.view_settings.look='AgX - Medium High Contrast'
sc.render.image_settings.file_format='PNG';sc.render.resolution_x=1050;sc.render.resolution_y=850;sc.render.resolution_percentage=100
B=lambda p:(p[0],-p[2],p[1])
def light(name,pos,target,power,c,size):
 d=bpy.data.lights.new(name,'AREA');d.energy=power;d.color=c;d.shape='DISK';d.size=size;o=bpy.data.objects.new(name,d);sc.collection.objects.link(o);o.location=B(pos);o.rotation_euler=(Vector(B(target))-o.location).to_track_quat('-Z','Y').to_euler()
light('Sun key',(-3,4,4),(0,.8,0),850,(1,.86,.79),3)
light('Sky fill',(4,2,3),(0,.8,0),650,(.78,.91,1),4)
light('Warm rim',(0,3,-4),(0,.8,0),800,(1,.73,.6),3)
# Floor for physical contact cues, visual only (not exported).
bpy.ops.mesh.primitive_plane_add(size=200,location=(0,0,-.002));o=bpy.context.object;m=bpy.data.materials.new('Pale studio');m.diffuse_color=(.44,.49,.50,1);m.use_nodes=True;m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.44,.49,.50,1);m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.86;o.data.materials.append(m)
def view(name,p,target,scale):
 d=bpy.data.cameras.new(name);o=bpy.data.objects.new(name,d);sc.collection.objects.link(o);o.location=B(p);o.rotation_euler=(Vector(B(target))-o.location).to_track_quat('-Z','Y').to_euler();d.type='ORTHO';d.ortho_scale=scale;sc.camera=o;sc.render.filepath=os.path.join(W,name+'.png');bpy.ops.render.render(write_still=True)
sc.frame_set(1)
view('rider_on_scooter_front',(3.5,2.5,4.8),(0,.84,.15),2.75)
view('rider_on_scooter_side',(4,1.6,.02),(0,.86,.12),2.75)

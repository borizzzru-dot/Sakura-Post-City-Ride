extends SceneTree
## Run after Godot editor --import. Tests the real compiled GLB, not mock data.
var tris: int = 0
var meshes: int = 0
var color_surfaces: int = 0
var palette_materials := {}
var surfaces: int = 0
var player: AnimationPlayer
var bounds := AABB()
var has_bounds := false
func traverse(n: Node) -> void:
	if n is MeshInstance3D:
		meshes += 1
		var m: Mesh = n.mesh
		if m:
			for i in m.get_surface_count():
				surfaces += 1
				var ma: Material = m.surface_get_material(i)
				if ma is StandardMaterial3D:
					assert(ma.vertex_color_use_as_albedo)
					palette_materials[ma.resource_name] = true
				var a: Array = m.surface_get_arrays(i)
				var colors: Variant = a[Mesh.ARRAY_COLOR]
				if colors != null and colors.size() > 0: color_surfaces += 1
				var ind: Variant = a[Mesh.ARRAY_INDEX]
				var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				tris += int((ind.size() if ind != null and ind.size()>0 else vs.size()) / 3.0)
			var box: AABB = n.global_transform * m.get_aabb()
			bounds = box if not has_bounds else bounds.merge(box)
			has_bounds = true
	if n is AnimationPlayer:
		player = n
	for c in n.get_children():
		traverse(c)
func _initialize() -> void:
	var p: PackedScene = load("res://assets/characters/sakura_rider.glb")
	assert(p != null)
	var n := p.instantiate()
	root.add_child.call_deferred(n)
	await process_frame
	traverse(n)
	assert(meshes >= 5 and meshes <= 9 and tris >= 28000 and tris <= 47000)
	assert(color_surfaces == surfaces and palette_materials.size() == 3)
	assert(bounds.position.y < -0.59 and bounds.end.y > 0.75 and bounds.end.z > 0.60)
	assert(player != null and player.has_animation("RideIdle"))
	var clip: Animation = player.get_animation("RideIdle")
	assert(clip.get_track_count() == 2 and clip.length > 3.0)
	var head := n.find_child("HeadPivot", true, false) as Node3D
	assert(head != null)
	player.play("RideIdle")
	player.advance(0.0)
	var pose_before := head.transform
	player.advance(0.8)
	assert(not pose_before.is_equal_approx(head.transform))
	print("HERO_ART PASS meshes=%d triangles=%d surfaces=%d idle=%.3fs bounds=%s" % [meshes, tris, surfaces, clip.length, str(bounds)])
	quit()

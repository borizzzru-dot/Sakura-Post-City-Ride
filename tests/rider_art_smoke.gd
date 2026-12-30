extends SceneTree
## Run after Godot editor --import. Tests the real compiled GLB, not mock data.
var tris: int = 0
var meshes: int = 0
var color_surfaces: int = 0
var face_textures: int = 0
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
					if ma.vertex_color_use_as_albedo:
						palette_materials[ma.resource_name] = true
					else:
						assert(ma.albedo_texture != null)
						face_textures += 1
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
	assert(meshes >= 11 and meshes <= 35 and tris >= 32000 and tris <= 75000)
	assert(color_surfaces + face_textures == surfaces and face_textures == 1 and palette_materials.size() == 3)
	assert(bounds.position.y < -0.8 and bounds.end.y > 0.75 and bounds.end.z > 0.60)
	assert(player != null and player.has_animation("RideIdle"))
	var clip: Animation = player.get_animation("RideIdle")
	assert(clip.get_track_count() >= 4 and clip.length > 3.0)
	var head := n.find_child("HeadPivot", true, false) as Node3D
	assert(head != null)
	assert(n.find_child("BlinkLeft", true, false) != null)
	assert(n.find_child("BlinkRight", true, false) != null)
	assert(n.find_child("SatchelPivot", true, false) != null)
	player.play("RideIdle")
	player.advance(0.0)
	var pose_before := head.transform
	player.advance(0.8)
	assert(not pose_before.is_equal_approx(head.transform))
	for side in ["Left", "Right"]:
		for segment in ["Thigh", "Shin", "Foot"]:
			assert(n.find_child(side + segment, true, false) != null)
	var controller := PostalScooter.new()
	root.add_child(controller)
	controller.set_physics_process(false)
	controller.speed = 3.0
	controller.kick_phase = 0.18
	controller._pose_legs(1.0)
	var left: Node3D = controller.leg_nodes["LeftFoot"]
	var right: Node3D = controller.leg_nodes["RightFoot"]
	var left_position: Vector3 = left.position
	var right_before: Vector3 = right.position
	controller.kick_phase = 0.56
	controller._pose_legs(1.0)
	assert(left.position.is_equal_approx(left_position) and right.position.z < right_before.z - 0.20)
	assert(absf(controller.rider_model.position.y + right.position.y - 0.058) < 0.025)
	assert(absf(controller.rider_model.position.y + left.position.y - 0.195) < 0.015)
	# Sweep every kick stage and retain planted deck foot, with road contact
	# during the push. This tests the new dynamic pelvis rather than mocks.
	for i in range(101):
		controller.kick_phase = i / 101.0
		controller._pose_legs(1.0)
		assert(absf(controller.rider_model.position.y + left.position.y - 0.195) < 0.015)
		if controller.kick_phase >= 0.14 and controller.kick_phase <= 0.61:
			assert(absf(controller.rider_model.position.y + right.position.y - 0.058) < 0.025)
	assert(controller.front_wheel != null and controller.rear_wheel != null)
	assert(is_equal_approx(controller.WHEEL_RADIUS, 0.13))
	controller.free()
	print("HERO_ART PASS meshes=%d triangles=%d surfaces=%d idle=%.3fs bounds=%s" % [meshes, tris, surfaces, clip.length, str(bounds)])
	quit()

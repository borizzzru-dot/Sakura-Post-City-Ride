extends SceneTree
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var packed := load("res://scenes/town.tscn") as PackedScene
	var town := packed.instantiate()
	root.add_child(town)
	await process_frame
	await physics_frame
	await physics_frame
	var points := get_nodes_in_group("delivery_point")
	var spawns := get_nodes_in_group("spawn_point")
	assert(points.size() >= 8, "Missing delivery points")
	assert(spawns.size() == 1, "Expected one spawn")
	var ids: Dictionary = {}
	var physics := root.get_world_3d().direct_space_state
	var all_points := points + spawns
	for p: Node3D in all_points:
		assert(is_zero_approx(p.global_position.y), "Anchor not on ground")
		var pos := p.global_position
		var query := PhysicsRayQueryParameters3D.create(pos+Vector3(0,9,0),pos-Vector3(0,.4,0),1)
		var hit := physics.intersect_ray(query)
		assert(not hit.is_empty(), "Missing floor at "+p.name)
		assert(absf(hit.position.y) < .08, "Anchor obstructed "+p.name+str(hit.position))
		if p.is_in_group("delivery_point"):
			var id := str(p.get_meta("delivery_id",""))
			assert(not id.is_empty() and not ids.has(id), "Bad delivery id")
			assert(not str(p.get_meta("delivery_name","")).is_empty())
			ids[id] = true
			for dx: float in [-2.0,0.0,2.0]:
				for dz: float in [-2.0,0.0,2.0]:
					var q := pos + Vector3(dx,0,dz)
					var check := PhysicsRayQueryParameters3D.create(q+Vector3(0,3,0),q-Vector3(0,.4,0),1)
					var ground := physics.intersect_ray(check)
					assert(not ground.is_empty() and absf(ground.position.y) < .08,"Blocked delivery shoulder "+id+" "+str(q))
	var batches := town.get_node("TownBatches")
	var instances := 0
	for b: MultiMeshInstance3D in batches.get_children():
		assert(b.multimesh.instance_count > 0)
		instances += b.multimesh.instance_count
	assert(instances > 1000, "Town unexpectedly empty")
	print("TOWN_OK deliveries=", points.size(), " spawn=", spawns[0].global_position,
		" batches=",batches.get_child_count()," visual_instances=",instances,
		" collisions=",town.get_node("TownCollision").get_child_count())
	for p: Node3D in points:
		print(p.get_meta("delivery_id")," | ",p.get_meta("delivery_name")," | ",p.global_position)
	quit(0)

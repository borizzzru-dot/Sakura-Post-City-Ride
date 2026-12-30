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
	assert(points.size() >= 50, "Expanded districts missing delivery points")
	var district_counts := [0,0,0,0]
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
			var district := int(p.get_meta("district",-1))
			assert(district >= 0 and district <= 3,"Bad district metadata "+id)
			district_counts[district] += 1
			# Sample a connected, obstruction-free road route from the postal hub.
			var lane: float = 0.0
			for x: float in town.FULL_ROAD_X:
				if absf(x-pos.x) < absf(lane-pos.x):
					lane = x
			assert(absf(lane-pos.x)<6.0,"Marker off connected street "+id)
			var path := [spawns[0].global_position,Vector3(0,0,-55),Vector3(lane,0,-55),Vector3(lane,0,pos.z),pos]
			for leg in range(path.size()-1):
				var start: Vector3 = path[leg]
				var finish: Vector3 = path[leg+1]
				var steps := maxi(1,ceili(start.distance_to(finish)/3.0))
				for k in range(steps+1):
					var sample := start.lerp(finish,float(k)/steps)
					var q2 := PhysicsRayQueryParameters3D.create(sample+Vector3(0,9,0),sample-Vector3(0,.4,0),1)
					var road := physics.intersect_ray(q2)
					assert(not road.is_empty() and absf(road.position.y)<.08,"Disconnected route "+id+" "+str(sample))
			for dx: float in [-2.0,0.0,2.0]:
				for dz: float in [-2.0,0.0,2.0]:
					var q := pos + Vector3(dx,0,dz)
					var check := PhysicsRayQueryParameters3D.create(q+Vector3(0,3,0),q-Vector3(0,.4,0),1)
					var ground := physics.intersect_ray(check)
					assert(not ground.is_empty() and absf(ground.position.y) < .08,"Blocked delivery shoulder "+id+" "+str(q))
	assert(district_counts[0] == 11,"Original addresses lost")
	assert(district_counts[1] >= 12 and district_counts[2] >= 14 and district_counts[3] >= 14,"Incomplete expansion")
	assert(town.EAST-town.WEST == 480.0 and town.NORTH-town.SOUTH == 380.0)
	print("DISTRICTS_OK ",district_counts)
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
	# Finale is opt-in, visual only and safe to reapply on save load.
	var collision_count := town.get_node("TownCollision").get_child_count()
	var original_batches := batches.get_child_count()
	town.set_celebration(false)
	assert(not town.has_node("FestivalLanterns"),"Festival appeared before story completion")
	town.set_celebration(true)
	var festival := town.get_node("FestivalLanterns") as Node3D
	assert(festival.visible and festival.get_child_count()>0)
	var festival_batch_count := festival.get_child_count()
	town.set_celebration(true)
	assert(town.get_node("FestivalLanterns")==festival)
	assert(festival.get_child_count()==festival_batch_count)
	town.set_celebration(false)
	assert(not festival.visible)
	town.set_celebration(true)
	assert(festival.visible)
	assert(town.get_node("TownCollision").get_child_count()==collision_count)
	assert(batches.get_child_count()==original_batches)
	print("FESTIVAL_OK batches=",festival_batch_count)
	quit(0)

extends SceneTree
## Actual scene, real physics, area overlap, HUD callbacks and isolated local save.
var failed: bool = false
var game: Node

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error("SMOKE: " + message)

func frames(n: int) -> void:
	for i in range(n):
		await physics_frame

func touch(index: int, position: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)

func _run() -> void:
	var store: Node = root.get_node("ScoreStore")
	store.storage_path = "user://qa_sakura_progress_%s.json" % Time.get_ticks_usec()
	var legacy := FileAccess.open(store.storage_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version":1,"best_score":99,"total_points":100,"total_deliveries":0,"completed_shifts":0,"quality":"high"}))
	legacy.close()
	store.load_progress()
	check(store.best_score==99 and store.total_points==100 and store.story_chapter==0 and store.quality=="high","v1 save migration")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames(5)
	check(game.phase == "menu", "menu opens")
	check(game.rider.rider_model != null and game.rider.scooter_model != null, "real GLBs loaded")
	check(game.markers.size() == 51, "expanded city destinations")
	game.hud.menu_start_button.emit_signal("pressed")
	await frames(3)
	check(game.phase == "playing" and not game.session.timed, "start button opens untimed story")
	var route_count: int = game.session.route.size()
	check(route_count == 11, "eleven first chapter letters")
	for point in game.markers:
		check(CourierStory.REPLIES.has(str(point.get_meta("delivery_id",""))),"each address has unique dialogue")
	touch(1,game.hud.gas_center,true)
	touch(2,game.hud.stick_center+Vector2(40,0),true)
	await frames(4)
	check(game.hud.drive_throttle()>0.8 and game.hud.drive_steering()>0.4,"real two-finger gas and steer coexist")
	touch(1,game.hud.gas_center,false,true)
	touch(2,game.hud.stick_center,false,true)
	await frames(4)
	check(is_zero_approx(game.hud.drive_throttle()) and is_zero_approx(game.hud.drive_steering()),"cancelled touches release controls")
	game.reset_position()
	check(not game.try_deliver(), "remote delivery rejected")
	var at: Vector3 = game.rider.global_position
	Input.action_press("ride_accel")
	await frames(90)
	Input.action_release("ride_accel")
	check(game.rider.global_position.distance_to(at)>2.0, "accelerates through actual physics")
	var yaw: float = game.rider.rotation.y
	var screen_right: Vector3 = game.rig.camera.global_basis.x.normalized()
	var before_turn: Vector3 = game.rider.global_position
	Input.action_press("ride_right")
	await frames(20)
	Input.action_release("ride_right")
	check(wrapf(game.rider.rotation.y-yaw,-PI,PI)<-0.12,"right steering uses rider-right yaw")
	check(game.rider.forward_vector().dot(screen_right)>0.12 and (game.rider.global_position-before_turn).dot(screen_right)>0.03,"right input moves visibly screen-right in real chase camera")
	check(game.rider.visual.rotation.z>0.0 and game.rider.front_steering.rotation.y<0.0,"right visual lean and front wheel match actual turn")
	Input.action_press("ride_brake")
	await frames(80)
	Input.action_release("ride_brake")
	check(game.rider.actual_speed<0.3, "brake stops scooter")
	game.reset_position()
	await frames(4)
	screen_right = game.rig.camera.global_basis.x.normalized()
	var initial_heading: Vector3 = game.rider.forward_vector()
	var first_target: Vector3 = game.session.current()["position"] - game.rider.global_position
	check(first_target.dot(screen_right)<0.0 and game.hud.direction_angle<0.0,"arrow points screen-left toward actual first address")
	var left_origin: Vector3 = game.rider.global_position
	Input.action_press("ride_accel")
	Input.action_press("ride_left")
	await frames(35)
	Input.action_release("ride_left")
	Input.action_release("ride_accel")
	check((game.rider.forward_vector()-initial_heading).dot(screen_right)<-0.1 and (game.rider.global_position-left_origin).dot(screen_right)<-0.02,"left input moves visibly screen-left")
	game.reset_position()
	var time: float = game.session.remaining
	game.pause_ride()
	await frames(8)
	check(game.phase=="paused" and not paused and not game.rider.is_physics_processing() and is_equal_approx(game.session.remaining,time), "pause freezes simulation without globally blocking UI")
	var resume_at: Vector2 = game.hud.pause_resume_button.get_global_rect().get_center()
	touch(7,resume_at,true)
	touch(7,resume_at,false,true)
	check(game.phase=="paused","cancelled resume touch leaves pause")
	touch(8,resume_at,true)
	touch(8,resume_at,false)
	check(game.phase=="playing" and game.rider.is_physics_processing(), "resume via direct touch sequence")
	# Each subsequent address exercises actual colliders and HUD delivery
	# callback; repositioning here is isolated test setup, not a gameplay shortcut.
	game.reset_position()
	var first: Dictionary = game.session.current()
	var destination: Vector3 = first["position"]
	# Drive from the real spawn on streets using the same keyboard actions as
	# players, braking before the first address. No teleport for this delivery.
	for i in range(480):
		var offset: Vector3 = destination-game.rider.global_position
		var distance: float = Vector2(offset.x,offset.z).length()
		var error: float = wrapf(atan2(offset.x,offset.z)-game.rider.rotation.y,-PI,PI)
		Input.action_release("ride_left")
		Input.action_release("ride_right")
		if absf(error)>0.03:
			Input.action_press("ride_left" if error>0 else "ride_right",clampf(absf(error)*2,0.0,1.0))
		if distance > 4.0 + game.rider.actual_speed*game.rider.actual_speed/22.0:
			Input.action_release("ride_brake")
			Input.action_press("ride_accel",0.70)
		else:
			Input.action_release("ride_accel")
			Input.action_press("ride_brake")
		await physics_frame
		if game.marker.contains_rider(game.rider) and game.rider.actual_speed<0.8 and distance<=4.3:
			break
	for action in ["ride_accel","ride_left","ride_right","ride_brake"]:
		Input.action_release(action)
	check(game.marker.contains_rider(game.rider),"drive to first actual destination")
	game.hud.deliver_requested.emit()
	await frames(4)
	check(game.session.cursor==1 and game.session.score==100,"first delivery from actual route")
	store.load_progress()
	check(store.story_checkpoint.size()==1 and store.stamps.size()==1,"first letter checkpoint persisted")
	game.return_menu()
	game.start_ride()
	check(game.session.cursor==1 and game.session.score==100,"midchapter restart resumes delivery")
	for n in range(1,game.session.route.size()):
		var target: Dictionary = game.session.current()
		check(not target.is_empty(), "route target")
		game.rider.place_at(target["position"] + Vector3(0,.04,0),0)
		await frames(6)
		check(game.marker.contains_rider(game.rider),"real target overlap")
		game.hud.deliver_requested.emit()
		await frames(3)
		check(game.session.cursor==n+1,"delivery accepted exactly once")
		check(not game.try_deliver(),"duplicate delivery rejected")
	check(game.phase=="results" and game.session.score==1100,"story chapter result without timer")
	check(store.total_deliveries==route_count and store.completed_shifts==1 and store.story_chapter==1, "persistent shift totals")
	store.load_progress()
	check(store.total_deliveries==route_count and store.best_score==game.session.score and store.story_chapter==1,"reload saved totals")
	game.start_ride()
	check(game.session.score==0 and game.session.cursor==0 and game.phase=="playing","fresh story resets route")
	for item: Dictionary in game.session.route:
		check(int(item["district"])==1,"chapter 2 selects only northern district")
	game.return_menu()
	game._start_shift()
	check(game.session.timed and game.session.route.size()==6,"timed repeatable work")
	var before: float = game.session.remaining
	await frames(30)
	check(game.session.remaining<before,"timed route counts down")
	game.return_menu()
	game._start_free()
	check(not game.session.timed and game.session.route.size()==4,"free route without time")
	var previous_total: int = store.total_deliveries
	for n in range(4):
		var item: Dictionary = game.session.current()
		game.rider.place_at(item["position"] + Vector3(0,.04,0),0)
		await frames(6)
		check(game.try_deliver(),"free delivery %d" % n)
	check(game.phase=="playing" and game.session.cursor==0 and store.free_routes==1 and store.total_deliveries==previous_total+4,"free mode loops and saves without leaving play")
	game.return_menu()
	check(game.phase=="menu","menu returns")
	for chapter in range(1,4):
		game._start_story()
		check(game.chapter==chapter and game.session.route.size()==[11,12,14,14][chapter],"chapter has all addresses")
		for n in range(game.session.route.size()):
			var item: Dictionary = game.session.current()
			game.rider.place_at(item["position"] + Vector3(0,.04,0),0)
			await frames(6)
			check(game.try_deliver(),"story letter %d.%d" % [chapter,n])
		check(game.phase=="results" and store.story_chapter==chapter+1,"chapter unlock")
		game.return_menu()
	store.load_progress()
	check(store.story_chapter==4 and store.stamps.size()==51,"all chapters and unique stamps persist")
	game._start_free()
	check(game.session.active,"free roam remains available after ending")
	game.return_menu()
	for suffix in ["",".tmp",".bak"]:
		var path: String = store.storage_path + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	game.queue_free()
	await process_frame
	if not failed:
		print("PASS: real scene, physics, steering, braking, pause/resume, chapter and free deliveries, duplicate rejection, scoring, save, restart")
	quit(1 if failed else 0)

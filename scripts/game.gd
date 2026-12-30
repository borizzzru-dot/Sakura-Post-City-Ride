class_name SakuraGame
extends Node3D
## Owner of one local shift. Separate nodes own visuals, physics, signals,
## navigation beacon, UI and save; no network, account, or external service.

const TOWN_PATH: String = "res://scenes/town.tscn"
var town: Node3D
var rider: PostalScooter
var rig: PostalCamera
var marker: DeliveryTarget
var hud: PostalHUD
var sun: DirectionalLight3D
var portrait_fill: OmniLight3D
var portrait_rim: OmniLight3D
var environment: Environment
var session := DeliverySession.new()
var phase: String = "boot"
var spawn_position: Vector3
var spawn_yaw: float = 0.0
var markers: Array[Node] = []
var qa_throttle_logged: bool = false
var qa_steer_logged: bool = false
var pending_finish: bool = false
var play_kind: String = "story"
var chapter: int = 0
var completed_free_routes: int = 0

func _android_display_mode() -> void:
	if not OS.has_feature("android"):
		return
	# API 30 and earlier retain the system bars. Android 11 loses touch
	# input after foregrounding when Godot uses immersive mode. Verified
	# with both real virtual-device contacts and isolated nonimmersive QA.
	var sdk: int = 0
	if Engine.has_singleton("JavaClassWrapper"):
		var wrapper: Object = Engine.get_singleton("JavaClassWrapper")
		var build_version: Object = wrapper.call("wrap","android.os.Build$VERSION")
		if build_version != null:
			sdk = int(build_version.get("SDK_INT"))
	if sdk >= 31:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	_qa("SAKURA_QA_ANDROID_DISPLAY sdk=%d immersive=%s" % [sdk,str(sdk>=31)])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_actions()
	_make_lighting()
	var resource: Resource = load(TOWN_PATH) if ResourceLoader.exists(TOWN_PATH) else null
	if resource == null or not resource is PackedScene:
		push_error("Original town scene missing: " + TOWN_PATH)
		return
	town = (resource as PackedScene).instantiate() as Node3D
	if town == null:
		push_error("Town scene must have a Node3D root")
		return
	town.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(town)
	var spawn: Node3D = get_tree().get_first_node_in_group("spawn_point") as Node3D
	if spawn == null:
		push_error("Town requires a safe spawn marker")
		return
	spawn_position = spawn.global_position + Vector3(0.0, 0.035, 0.0)
	spawn_yaw = spawn.global_rotation.y
	markers = get_tree().get_nodes_in_group("delivery_point")
	if session.build_route(markers, spawn_position) < 6:
		push_error("Town requires at least six valid unique delivery addresses")
		return
	rider = PostalScooter.new()
	rider.name = "PlayerScooter"
	rider.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(rider)
	rider.set_start(spawn_position, spawn_yaw)
	rider.reset_to_start()
	# Small non-shadow-casting portrait fill only for the title composition.
	# During gameplay the city uses the single directional sun.
	portrait_fill = OmniLight3D.new()
	portrait_fill.name = "PortraitFill"
	portrait_fill.position = Vector3(0.45,1.55,1.4)
	portrait_fill.light_energy = 2.0
	portrait_fill.light_color = Color("#fff4ec")
	portrait_fill.omni_range = 3.5
	portrait_fill.omni_attenuation = 1.4
	portrait_fill.shadow_enabled = false
	# Illuminate the new detailed model rather than washing out the scooter or
	# street. All camera/sun layers remain enabled; only this fill is selective.
	portrait_fill.light_cull_mask = 2
	if rider.rider_model != null:
		for mesh in rider.rider_model.find_children("*","MeshInstance3D",true,false):
			(mesh as MeshInstance3D).layers = 2
	rider.add_child(portrait_fill)
	portrait_rim = OmniLight3D.new()
	portrait_rim.position = Vector3(-0.8,1.72,-0.9)
	portrait_rim.light_color = Color("#dce9ff")
	portrait_rim.light_energy = 0.8
	portrait_rim.omni_range = 2.8
	portrait_rim.light_cull_mask = 2
	portrait_rim.shadow_enabled = false
	rider.add_child(portrait_rim)
	rig = PostalCamera.new()
	rig.name = "CameraRig"
	rig.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(rig)
	rig.follow(rider)
	marker = DeliveryTarget.new()
	marker.name = "CurrentDelivery"
	marker.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(marker)
	var layer := CanvasLayer.new()
	layer.name = "Interface"
	layer.layer = 10
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	hud = PostalHUD.new()
	hud.name = "CourierHUD"
	layer.add_child(hud)
	hud.start_requested.connect(_start_story)
	hud.shift_requested.connect(_start_shift)
	hud.free_requested.connect(_start_free)
	hud.pause_requested.connect(pause_ride)
	hud.resume_requested.connect(resume_ride)
	hud.restart_requested.connect(start_ride)
	hud.menu_requested.connect(return_menu)
	hud.deliver_requested.connect(try_deliver)
	hud.camera_requested.connect(rig.cycle_view)
	hud.reset_requested.connect(reset_position)
	hud.quality_requested.connect(_toggle_quality)
	hud.portrait_requested.connect(_toggle_portrait)
	_apply_quality()
	return_menu()
	_android_display_mode()
	_qa("SAKURA_QA_MENU_READY")

func _make_lighting() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var material := ProceduralSkyMaterial.new()
	material.sky_top_color = Color("#80b6de")
	material.sky_horizon_color = Color("#d5ebf2")
	material.sky_curve = 0.24
	material.ground_bottom_color = Color("#a9bec2")
	material.ground_horizon_color = Color("#d5ebf2")
	material.sun_angle_max = 8.0
	sky.sky_material = material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#eff2ff")
	environment.ambient_light_energy = 0.58
	environment.fog_enabled = true
	environment.fog_density = 0.0016
	environment.fog_light_color = Color("#c7ddeb")
	environment.fog_sky_affect = 0.15
	var world := WorldEnvironment.new()
	world.name = "DaylightEnvironment"
	world.environment = environment
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.name = "GoldenMorningSun"
	sun.rotation_degrees = Vector3(-52.0,-38.0,0.0)
	sun.light_color = Color("#fff1e3")
	sun.light_energy = 0.68
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 58.0
	add_child(sun)

func _register_actions() -> void:
	var bindings := {
		"ride_accel": [KEY_W, KEY_UP],
		"ride_reverse": [KEY_S, KEY_DOWN],
		"ride_left": [KEY_A, KEY_LEFT],
		"ride_right": [KEY_D, KEY_RIGHT],
		"ride_brake": [KEY_SPACE],
		"ride_deliver": [KEY_E],
		"ride_reset": [KEY_R],
		"ride_camera": [KEY_V, KEY_C],
		"ride_pause": [KEY_ESCAPE, KEY_P]
	}
	for action in bindings:
		if not InputMap.has_action(action):
			InputMap.add_action(action,0.12)
		for code in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			if not InputMap.action_has_event(action,event):
				InputMap.action_add_event(action,event)

func _qa(message: String) -> void:
	if OS.is_debug_build():
		print(message)

func _apply_quality() -> void:
	var high: bool = ScoreStore.quality == "high"
	# Keep sharp UI at full resolution; only 3D render scale is reduced on
	# ordinary mobile hardware. No heavy GI/temporal effects.
	get_viewport().scaling_3d_scale = 1.0 if high or phase == "menu" or not OS.has_feature("android") else 0.82
	get_viewport().msaa_3d = Viewport.MSAA_2X if high or not OS.has_feature("android") else Viewport.MSAA_DISABLED
	sun.directional_shadow_max_distance = 72.0 if high else 55.0
	sun.shadow_blur = 1.5 if high else 1.0
	Engine.max_fps = 60 if high or not OS.has_feature("android") else 45
	if hud != null:
		hud.set_records(ScoreStore.best_score,ScoreStore.total_deliveries,ScoreStore.quality)

func _toggle_quality() -> void:
	var next: String = "high" if ScoreStore.quality == "balanced" else "balanced"
	if not ScoreStore.set_quality(next):
		hud.notify("Не удалось сохранить настройки")
	_apply_quality()

func _toggle_portrait() -> void:
	if phase != "menu":
		return
	var close: bool = rig.view_mode != "portrait"
	rig.set_view("portrait" if close else "hero")
	rig.snap()
	hud.portrait_button.text = "Сакура • полный рост" if close else "Сакура • портрет"

func return_menu() -> void:
	if rider == null or hud == null:
		return
	get_tree().paused = false
	_set_world_running(true)
	if phase in ["playing","paused"] and play_kind == "free" and session.active and session.cursor > 0:
		ScoreStore.record_shift(session.finish(),session.cursor,false)
	phase = "menu"
	_apply_quality()
	portrait_fill.visible = true
	portrait_rim.visible = true
	hud.portrait_button.text = "Сакура • портрет"
	town.call("set_celebration", ScoreStore.story_chapter >= 4)
	session.active = false
	pending_finish = false
	rider.driving = false
	rider.place_at(spawn_position + Vector3(0.0,0.0,9.0),spawn_yaw+PI)
	hud.set_story(ScoreStore.story_chapter)
	marker.clear_target()
	rig.set_view("hero")
	rig.snap()
	hud.set_records(ScoreStore.best_score,ScoreStore.total_deliveries,ScoreStore.quality)
	hud.set_mode("menu")

func _start_story() -> void:
	play_kind = "story"
	start_ride()

func _start_shift() -> void:
	play_kind = "shift"
	start_ride()

func _start_free() -> void:
	play_kind = "free"
	start_ride()

func start_ride() -> void:
	if rider == null or hud == null:
		return
	get_tree().paused = false
	_set_world_running(true)
	phase = "playing"
	_apply_quality()
	portrait_fill.visible = false
	portrait_rim.visible = false
	pending_finish = false
	qa_throttle_logged = false
	qa_steer_logged = false
	rider.reset_to_start()
	rider.driving = true
	hud.clear_touch()
	chapter = clampi(ScoreStore.story_chapter,0,3)
	if play_kind == "story" and ScoreStore.story_chapter >= 4:
		chapter = randi_range(0,3)
	completed_free_routes = 0
	var district: int = chapter if play_kind == "story" else (randi_range(0,chapter) if play_kind=="shift" else -1)
	var limit: int = 0 if play_kind == "story" else (6 if play_kind=="shift" else 4)
	session.build_route(markers,spawn_position,district,clampi(ScoreStore.story_chapter,0,3),limit,play_kind!="story")
	hud.play_kind = play_kind
	if not session.begin(play_kind=="shift", DeliverySession.SHIFT_SECONDS):
		return_menu()
		return
	if play_kind=="story" and ScoreStore.story_chapter < 4:
		for item: Dictionary in session.route:
			var id: String = str(item["id"])
			if not ScoreStore.story_checkpoint.has(id):
				break
			session.delivered[id]=true
			session.cursor+=1
			session.score+=DeliverySession.POINTS_PER_LETTER
	marker.show_target(session.current())
	rig.set_view("chase")
	rig.snap()
	hud.set_mode("playing")
	hud.notify("Толкайся ногой • остановись у золотой метки",3.0)
	_update_hud()
	_qa("SAKURA_QA_START_RIDE")

func _set_world_running(running: bool) -> void:
	# Pause only simulation. Keeping SceneTree input/render active avoids the
	# Android 11 activity-resume edge case where a globally paused tree
	# displays its last frame but no longer handles the first touch.
	if rider != null:
		rider.set_physics_process(running)
		var animator: AnimationPlayer = rider.rider_model.find_child("AnimationPlayer",true,false) as AnimationPlayer if rider.rider_model != null else null
		if animator != null:
			if running:
				animator.play("RideIdle")
			else:
				animator.pause()
	if rig != null:
		rig.set_physics_process(running)
	if town != null:
		town.set_process(running)
	if marker != null:
		marker.set_process(running)

func pause_ride() -> void:
	if phase != "playing":
		return
	phase = "paused"
	rider.driving = false
	rider.stop_input()
	rider.speed = 0.0
	hud.clear_touch()
	hud.set_mode("paused")
	_set_world_running(false)
	_qa("SAKURA_QA_PAUSE_RIDE")

func resume_ride() -> void:
	if phase != "paused":
		return
	get_tree().paused = false
	_set_world_running(true)
	phase = "playing"
	hud.clear_touch()
	rider.stop_input()
	rider.driving = true
	hud.set_mode("playing")
	_qa("SAKURA_QA_RESUME_RIDE")

func reset_position() -> void:
	if phase != "playing":
		return
	rider.reset_to_start()
	hud.clear_touch()
	rig.set_view("chase")
	rig.snap()
	hud.notify("Ты снова у почты. Письма сохранены.")
	_update_hud()

func _notification(what: int) -> void:
	if not OS.has_feature("android") or hud == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if phase == "playing":
			pause_ride()
		hud.clear_touch()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		hud.clear_touch()
		get_viewport().gui_release_focus()
		hud.call_deferred("_layout")
		_qa("SAKURA_QA_APP_FOREGROUND")

func try_deliver() -> bool:
	if phase != "playing" or pending_finish:
		return false
	var target: Dictionary = session.current()
	if target.is_empty():
		return false
	var eligible: bool = session.deliver(str(target["id"]),rider.global_position,rider.actual_speed,marker.contains_rider(rider))
	if not eligible:
		if session.current_distance(rider.global_position) > DeliverySession.RANGE_METERS:
			hud.notify("Подъедь ближе к золотой метке")
		else:
			hud.notify("Останови самокат для вручения")
		return false
	ScoreStore.remember_stamp(str(target["id"]))
	if play_kind=="story" and ScoreStore.story_chapter<4 and not session.is_complete():
		if not ScoreStore.record_story_letter(str(target["id"])):
			hud.notify("Не удалось сохранить письмо",3.0)
		else:
			hud.notify(CourierStory.reply(str(target["id"])),6.0)
	else:
		hud.notify(CourierStory.reply(str(target["id"])) if play_kind=="story" else "+100 баллов • Письмо доставлено",3.6)
	if session.is_complete():
		if play_kind == "free":
			var points: int = session.finish()
			var saved: bool = ScoreStore.record_shift(points,session.cursor,true,-1,true)
			completed_free_routes += 1
			session.build_route(markers,rider.global_position,-1,clampi(ScoreStore.story_chapter,0,3),4,true)
			session.begin(false)
			marker.show_target(session.current())
			hud.notify(("Маршрут завершён! Новые письма • %d" % completed_free_routes) if saved else "Маршрут пройден; запись не сохранена",3.5)
		else:
			pending_finish = true
			marker.clear_target()
			_finish_shift()
	else:
		marker.show_target(session.current())
	_update_hud()
	return true

func _finish_shift() -> void:
	if phase != "playing" or not session.active:
		return
	phase = "results"
	var completed: bool = session.is_complete()
	var points: int = session.finish()
	var saved: bool = ScoreStore.record_shift(points,session.cursor,completed,chapter+1 if play_kind=="story" and completed else -1)
	rider.driving = false
	rider.stop_input()
	marker.clear_target()
	hud.clear_touch()
	hud.set_results(points,session.cursor,session.route.size(),session.time_bonus,ScoreStore.best_score,saved)
	if completed and play_kind=="story":
		town.call("set_celebration",ScoreStore.story_chapter>=4)
		hud.set_chapter_result(chapter, CourierStory.reply(str(session.route.back()["id"])))
	hud.set_mode("results")
	_qa("SAKURA_QA_SHIFT_END")

func _process(delta: float) -> void:
	if rider == null or hud == null:
		return
	if phase == "paused":
		if Input.is_action_just_pressed("ride_pause"):
			resume_ride()
		return
	if phase != "playing":
		return
	if Input.is_action_just_pressed("ride_pause"):
		pause_ride()
		return
	if Input.is_action_just_pressed("ride_reset"):
		reset_position()
	if Input.is_action_just_pressed("ride_camera"):
		rig.cycle_view()
	var steer: float = clampf(hud.drive_steering()+Input.get_axis("ride_left","ride_right"),-1.0,1.0)
	var throttle: float = clampf(hud.drive_throttle()+Input.get_axis("ride_reverse","ride_accel"),-1.0,1.0)
	var brake: bool = hud.drive_brake() or Input.is_action_pressed("ride_brake")
	rider.set_controls(steer,throttle,brake)
	if not qa_throttle_logged and throttle > 0.2:
		qa_throttle_logged = true
		_qa("SAKURA_QA_THROTTLE")
	if not qa_steer_logged and absf(steer) > 0.2:
		qa_steer_logged = true
		_qa("SAKURA_QA_STEER")
	if Input.is_action_just_pressed("ride_deliver"):
		try_deliver()
	if phase != "playing":
		return
	session.tick(delta)
	if session.timed and session.remaining <= 0.0:
		_finish_shift()
		return
	var pos: Vector3 = rider.global_position
	if pos.x < -242.0 or pos.x > 242.0 or pos.z < -112.0 or pos.z > 272.0 or pos.y < -5.0:
		reset_position()
	_update_hud()

func _update_hud() -> void:
	if phase != "playing" or hud == null:
		return
	var target: Dictionary = session.current()
	if target.is_empty():
		return
	var p: Vector3 = target["position"]
	var relative: Vector3 = p - rider.global_position
	# Clockwise on the HUD is rider-right, local -X for our +Z model.
	var angle: float = wrapf(rider.rotation.y-atan2(relative.x,relative.z),-PI,PI)
	var distance: float = session.current_distance(rider.global_position)
	var inside: bool = marker.contains_rider(rider)
	hud.update_game(session.score,session.cursor,session.route.size(),session.remaining if session.timed else -1.0,str(target["name"]),distance,
		session.eligible(rider.global_position,rider.actual_speed,inside),distance<=DeliverySession.RANGE_METERS,
		angle,rider.global_position,rider.rotation.y,rider.actual_speed*3.6,session.route,session.cursor)

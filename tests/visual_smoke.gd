extends SceneTree
## Screenshot the actual game scene, not a mockup.
var game: Node
var failed: bool = false

func _initialize() -> void:
	call_deferred("_run")

func capture(name: String) -> void:
	for i in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_width()<640 or image.get_height()<360:
		push_error("Screenshot unavailable: "+name)
		failed = true
		return
	var path: String = "res://build/screenshots/"+name+".png"
	DirAccess.make_dir_recursive_absolute("res://build/screenshots")
	var ignore: FileAccess = FileAccess.open("res://build/.gdignore",FileAccess.WRITE)
	if ignore != null:
		ignore.close()
	if image.save_png(path) != OK:
		push_error("Screenshot write failed: "+name)
		failed = true
	print("RENDER "+path+" "+str(image.get_size()))

func _run() -> void:
	root.size = Vector2i(1280,720)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await capture("menu")
	check_menu_layout()
	game.hud.portrait_button.emit_signal("pressed")
	await capture("menu-portrait")
	game.hud.visible = false
	var face_anim: AnimationPlayer = game.rider.rider_model.find_child("AnimationPlayer",true,false) as AnimationPlayer
	if face_anim != null:
		face_anim.seek(0.10,true)
		face_anim.pause()
	game.rig.set_view("proof_portrait")
	game.rig.snap()
	await capture("sakura-portrait-proof")
	game.rig.set_view("proof_body")
	game.rig.snap()
	await capture("sakura-body-proof")
	if face_anim != null:
		face_anim.play("RideIdle")
	game.hud.visible = true
	game.rig.set_view("hero")
	game.rig.snap()
	root.size = Vector2i(1600,720)
	await capture("menu-ultrawide")
	check_menu_layout()
	root.size = Vector2i(1280,720)
	game.hud.menu_start_button.emit_signal("pressed")
	await capture("ride")
	Input.action_press("ride_accel")
	for i in range(32):
		await physics_frame
	await capture("sakura-motion-proof")
	game.rig.set_view("proof_kick")
	game.rig.snap()
	var planted: bool = false
	for i in range(120):
		await physics_frame
		if game.rider.kick_phase>0.45 and game.rider.kick_phase<0.57 and game.rider.kick_blend>0.95:
			planted = true
			break
	if not planted:
		push_error("No actual planted kick pose at speed")
		failed = true
	var foot: Node3D = game.rider.leg_nodes["RightFoot"]
	var deck: Node3D = game.rider.leg_nodes["LeftFoot"]
	if foot.global_position.y >= deck.global_position.y - 0.08:
		push_error("Kick foot not grounded beneath deck foot")
		failed = true
	# Freeze the real rider at the selected rendered phase for evidence only.
	game.rider.set_physics_process(false)
	game.rig.snap()
	game.hud.toast_time = 0.0
	game.hud.visible = false
	await capture("sakura-kick-body-proof")
	game.hud.visible = true
	await capture("sakura-kick-proof")
	game.rider.set_physics_process(true)
	Input.action_release("ride_accel")
	game.reset_position()
	game.rig.set_view("front")
	game.rig.snap()
	await capture("front")
	game.rig.set_view("chase")
	game.rig.snap()
	var target: Dictionary = game.session.current()
	game.rider.place_at(target["position"] + Vector3(0,.04,-2.0),0)
	game.rig.snap()
	for i in range(6):
		await physics_frame
	await capture("delivery")
	check_visual()
	var locations: Array[Vector3] = [Vector3(-25,.04,165), Vector3(-159,.04,0), Vector3(226,.04,-55)]
	for district in range(1,4):
		var store: Node = root.get_node("ScoreStore")
		store.story_chapter = district
		game._start_story()
		game.rider.place_at(locations[district-1],0.0)
		game.hud.toast_time = 0.0
		game.rig.snap()
		await capture("district-%d" % district)
	game.town.set_celebration(true)
	game.rider.place_at(Vector3(0,.04,-94),0.0)
	game.rig.snap()
	await capture("festival")
	game.hud.set_results(1400,14,14,0,1400,true)
	game.hud.set_chapter_result(3,CourierStory.reply("pearl_house"))
	game.hud.set_mode("results")
	await capture("final-letter")
	check_panel_layout(game.hud.results_panel,"Final letter")
	root.size = Vector2i(1600,720)
	await capture("final-letter-ultrawide")
	check_panel_layout(game.hud.results_panel,"Final letter ultrawide")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)

func check_menu_layout() -> void:
	check_panel_layout(game.hud.menu_panel,"Title menu")

func check_panel_layout(control: Control, title: String) -> void:
	var panel: Rect2 = control.get_global_rect()
	if panel.position.x < -0.5 or panel.position.y < -0.5 or panel.end.x > game.hud.size.x+0.5 or panel.end.y > game.hud.size.y+0.5:
		push_error(title+" outside safe logical canvas: "+str(panel)+" / "+str(game.hud.size))
		failed = true

func check_visual() -> void:
	if game.rider.rider_model == null or game.rider.scooter_model == null or game.phase!="playing":
		push_error("Actual visuals or entry point missing")
		failed = true

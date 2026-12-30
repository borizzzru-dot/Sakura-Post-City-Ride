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
	root.size = Vector2i(1600,720)
	await capture("menu-ultrawide")
	root.size = Vector2i(1280,720)
	game.hud.menu_start_button.emit_signal("pressed")
	await capture("ride")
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
	for district in range(1,4):
		for anchor: Node in game.markers:
			if int(anchor.get_meta("district",0)) != district:
				continue
			game.rider.place_at((anchor as Node3D).global_position+Vector3(0.0,.04,-2.0),0.0)
			game.rig.snap()
			await capture("district-%d" % district)
			break
	game.town.set_celebration(true)
	game.rider.place_at(Vector3(0,.04,-66),0.0)
	game.rig.snap()
	await capture("festival")
	game.queue_free()
	await process_frame
	quit(1 if failed else 0)

func check_visual() -> void:
	if game.rider.rider_model == null or game.rider.scooter_model == null or game.phase!="playing":
		push_error("Actual visuals or entry point missing")
		failed = true

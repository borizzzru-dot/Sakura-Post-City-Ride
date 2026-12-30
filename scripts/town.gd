extends Node3D
## Sakura Post – original low-poly town, generated deterministically in metres.
## A single collision body and spatially bucketed, vertex-coloured MultiMeshes
## make hundreds of architectural details cheaper than individual draw calls.

const WEST := -240.0
const EAST := 240.0
const SOUTH := -110.0
const NORTH := 270.0
const CORE_WEST := -90.0
const CORE_EAST := 90.0
const CORE_NORTH := 110.0
const FULL_ROAD_X := [-195.0,-125.0,-45.0,0.0,45.0,125.0,195.0]
const FULL_ROAD_Z := [-55.0,0.0,55.0,110.0,165.0,220.0]
const DISTRICT_NAMES := ["Почтовый квартал","Садовые холмы","Старый город","Морская гавань"]
const ROAD_X := [-45.0, 0.0, 45.0]
const ROAD_Z := [-55.0, 0.0, 55.0]
const ASPHALT := Color("#5c6973")
const PAVEMENT := Color("#a79b88")
const CURB := Color("#928774")
const GRASS := Color("#527b50")
const GROUND := Color("#617e56")
const INK := Color("#3c5660")
const TIMBER := Color("#71564e")
const WINDOW := Color("#38535e")
const ROSE := Color("#e99ab2")
const GOLD := Color("#f4ca86")
const WHITE := Color("#fff6de")
const WALLS := [Color("#e7be91"), Color("#c1d8cd"), Color("#e3aa9a"), Color("#e8d7a6"), Color("#b8c7a1"), Color("#cfb2cf")]
const ROOFS := [Color("#405866"),Color("#51676f"),Color("#776052"),Color("#52746d"),Color("#535667"),Color("#8b655a")]
const PINKS := [Color("#efacbe"), Color("#e888ab"), Color("#f5c5cb"), Color("#f3a5bf"), Color("#f8d7ce"), Color("#dc88af")]
const ROAD_DASH := Color("#f1ddb1")
const SEED := 3122026

var delivery_points: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var _batch: Dictionary = {}
var _meshes: Dictionary = {}
var _solid: StaticBody3D
var _mat: StandardMaterial3D
var _shape_count := 0
var _celebration_root: Node3D

func _ready() -> void:
	_rng.seed = SEED
	_setup_meshes()
	_solid = StaticBody3D.new()
	_solid.name = "TownCollision"
	_solid.collision_layer = 1
	_solid.collision_mask = 0
	add_child(_solid)
	_make_terrain()
	_make_streets()
	_make_neighborhood()
	_make_street_furniture()
	_make_canalside()
	_make_expanded_streets()
	_make_road_details()
	_make_districts()
	_make_north_canal()
	_make_background()
	_make_southern_coast()
	_make_district_streetscapes()
	_make_ambient_details()
	_make_residents()
	_make_spawn()
	_flush_batches()

func get_delivery_points() -> Array[Node3D]:
	return delivery_points

func _setup_meshes() -> void:
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.albedo_color = Color.WHITE
	_mat.roughness = 0.93
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	_meshes["box"] = b
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 9
	ball.rings = 4
	_meshes["ball"] = ball
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.44
	trunk.bottom_radius = 0.50
	trunk.height = 1.0
	trunk.radial_segments = 8
	_meshes["cyl"] = trunk
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.5
	cone.height = 1.0
	cone.radial_segments = 10
	_meshes["cone"] = cone
	var prism := PrismMesh.new()
	prism.size = Vector3.ONE
	prism.left_to_right = 0.5
	_meshes["prism"] = prism

func _put(kind: String, pos: Vector3, size: Vector3, color: Color, basis: Basis = Basis.IDENTITY, casts_shadow: bool = true) -> void:
	# Mesh groups are both primitive- and spatially partitioned for culling.
	# Large base surfaces and long rails occupy their own grid buckets.
	# Thin near-ground markings and horizontal surfaces receive building shadows
	# but must not self-shadow against their own nearly coplanar layers.
	if kind == "box" and pos.y < 0.15 and size.y < 0.17:
		casts_shadow = false
	var key := "%s%s_%d_%d" % ["flat_" if not casts_shadow else "", kind, floori(pos.x / 38.0), floori(pos.z / 42.0)]
	if not _batch.has(key):
		_batch[key] = {"kind": kind, "transforms": [], "colors": []}
	var entry: Dictionary = _batch[key]
	entry.transforms.append(Transform3D(basis.scaled_local(size), pos))
	entry.colors.append(color)

func _box(pos: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
	_put("box", pos, size, color, Basis(Vector3.UP, yaw))

func _ball(pos: Vector3, size: Vector3, color: Color) -> void:
	_put("ball", pos, size, color)

func _segment(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var delta := b - a
	if delta.length_squared() < 0.0001:
		return
	var axis := Basis(Quaternion(Vector3.UP, delta.normalized()))
	_put("cyl", (a + b) * 0.5, Vector3(width, delta.length(), width), color, axis)

func _collide(pos: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var c := CollisionShape3D.new()
	c.name = "Solid_%03d" % _shape_count
	_shape_count += 1
	c.shape = shape
	c.position = pos
	c.rotation.y = yaw
	_solid.add_child(c)

func _flush_batches(node_name: String = "TownBatches", override_material: Material = null) -> Node3D:
	var render_root := Node3D.new()
	render_root.name = node_name
	add_child(render_root)
	for key: String in _batch:
		var entry: Dictionary = _batch[key]
		var transforms: Array = entry.transforms
		var colors: Array = entry.colors
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _meshes.get(entry.kind)
		mm.instance_count = transforms.size()
		for i in range(transforms.size()):
			mm.set_instance_transform(i, transforms[i])
			mm.set_instance_color(i, colors[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = key
		mi.multimesh = mm
		mi.material_override = override_material if override_material != null else _mat
		# Low-cost directional shadows; disable on very distant hills only.
		if override_material != null or key.begins_with("flat_") or (key.begins_with("ball") and (absf(transforms[0].origin.z) > 280.0 or absf(transforms[0].origin.x) > 245.0)):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Spatially partitioned groups keep draw calls and offscreen detail bounded.
		# No range cutoff on road or landmarks, avoiding visible terrain popping.
		render_root.add_child(mi)
	return render_root

func _surface_rect(x0: float, x1: float, z0: float, z1: float, top: float, thick: float, color: Color, collision: bool = false) -> void:
	var center := Vector3((x0 + x1) * 0.5, top - thick * 0.5, (z0 + z1) * 0.5)
	var size := Vector3(x1 - x0, thick, z1 - z0)
	_put("box", center, size, color, Basis.IDENTITY, false)
	if collision:
		_collide(center, size)

func _make_terrain() -> void:
	# Continuous collision floor except the canal; new districts share the original street network.
	_surface_rect(-355, 240,-225,400,-0.92,0.82,Color("#9bb597"))
	_surface_rect(240,430,-260,450,-0.50,0.28,Color("#5c96b2"))
	_surface_rect(WEST,76.0,SOUTH,NORTH,0.0,0.7,GROUND,true)
	_surface_rect(84.0,EAST,SOUTH,NORTH,0.0,0.7,GROUND,true)
	_surface_rect(76.0,84.0,SOUTH,NORTH,-0.48,0.28,Color("#5c9ba9"))
	_surface_rect(74.8,76.0,SOUTH,NORTH,0.06,0.48,Color("#afa293"))
	_surface_rect(84.0,85.0,SOUTH,NORTH,0.06,0.48,Color("#afa293"))
	_collide(Vector3(WEST-.25,1.1,(SOUTH+NORTH)/2.0),Vector3(.5,2.2,NORTH-SOUTH))
	_collide(Vector3(EAST+.25,1.1,(SOUTH+NORTH)/2.0),Vector3(.5,2.2,NORTH-SOUTH))
	_collide(Vector3(0,1.1,SOUTH-.25),Vector3(EAST-WEST,2.2,.5))
	_collide(Vector3(0,1.1,NORTH+.25),Vector3(EAST-WEST,2.2,.5))
	for p in [Vector2(-79,-83),Vector2(-79,-28),Vector2(-79,28),Vector2(-79,84),Vector2(69,-86),Vector2(69,-28),Vector2(69,29),Vector2(69,83)]:
		_surface_rect(p.x-5,p.x+5,p.y-17,p.y+17,0.035,0.08,GRASS)

func _road_half(x: float) -> float:
	return 5.5 if is_zero_approx(x) else 4.5

func _near_cross(value: float, marks: Array, distance: float) -> bool:
	for m: float in marks:
		if absf(value - m) < distance:
			return true
	return false

func _make_streets() -> void:
	# Drive surfaces only visual: avoid tiny raised curb collision on scooter tyres.
	for x: float in ROAD_X:
		var h := _road_half(x)
		_surface_rect(x-h, x+h, SOUTH, CORE_NORTH, 0.033, 0.036, ASPHALT)
		for z: float in range(-102, 106, 8):
			if not _near_cross(z, ROAD_Z, 8.0):
				_box(Vector3(x, 0.040, z), Vector3(0.13,0.016,3.2), ROAD_DASH)
		for side: float in [-1.0,1.0]:
			# Quarter blocks between transverse links, not across junctions.
			for pair in [[-110.0,-61.0],[-49.0,-6.0],[6.0,49.0],[61.0,110.0]]:
				var z0: float = pair[0]
				var z1: float = pair[1]
				var sx := x + side * (h + 1.3)
				_surface_rect(sx-1.25, sx+1.25, z0,z1,0.09,0.11,PAVEMENT)
				_box(Vector3(x+side*(h+0.08),0.10,(z0+z1)*0.5),Vector3(0.18,0.14,z1-z0),CURB)
				# Thin transverse joints in the pavement add rhythm.
				for zz in range(ceili(z0+1), floori(z1), 5):
					_box(Vector3(sx,0.096,zz),Vector3(2.3,0.011,0.035),Color("#b5aa9e"))
	for z: float in ROAD_Z:
		# Transverse strips meet the longitudinal strips without overlapping faces.
		for run: Array in [[CORE_WEST,-49.5],[-40.5,-5.5],[5.5,40.5],[49.5,CORE_EAST]]:
			_surface_rect(run[0],run[1],z-4.5,z+4.5,0.033,0.036,ASPHALT)
		# Bridges exactly align with horizontal carriageways.
		_surface_rect(76.0,84.0,z-6.9,z+6.9,0.0,0.64,Color("#bdb4a7"),true)
		for x in range(-84,87,8):
			if not _near_cross(x, ROAD_X, 9.0):
				_box(Vector3(x,0.039,z),Vector3(3.0,0.014,0.12),ROAD_DASH)
		for side: float in [-1.0,1.0]:
			for pair in [[-90.0,-50.0],[-40.0,-6.0],[6.0,40.0],[50.0,90.0]]:
				var x0: float = pair[0]
				var x1: float = pair[1]
				var sz := z + side * 5.8
				_surface_rect(x0,x1,sz-1.25,sz+1.25,0.09,0.11,PAVEMENT)
				_box(Vector3((x0+x1)*0.5,0.10,z+side*4.6),Vector3(x1-x0,0.14,0.18),CURB)
	# Zebra crossings at all nine junctions, four approaches each.
	for x: float in ROAD_X:
		for z: float in ROAD_Z:
			var h := _road_half(x)
			for side: float in [-1.0,1.0]:
				for i in range(-4,5):
					var offset := i * 0.91
					if absf(offset) < h - 0.45:
						_box(Vector3(x+offset,0.046,z+side*6.15),Vector3(0.54,0.014,2.25),WHITE)
					_box(Vector3(x+side*(h+1.5),0.044,z+offset),Vector3(2.25,0.014,0.54),WHITE)
				_box(Vector3(x,0.043,z+side*8.0),Vector3(h*2-0.55,0.014,0.15),ROAD_DASH)

# Architecture functions use a local coordinate basis; +Z is the façade.
func _local(origin: Vector3, yaw: float, p: Vector3) -> Vector3:
	return origin + Basis(Vector3.UP,yaw) * p

func _detail(origin: Vector3, yaw: float, pos: Vector3, size: Vector3, color: Color, local_rot: Vector3 = Vector3.ZERO, kind: String = "box") -> void:
	var b := Basis(Vector3.UP,yaw) * Basis.from_euler(local_rot)
	_put(kind, _local(origin,yaw,pos),size,color,b)

func _window(origin: Vector3, yaw: float, px: float, py: float, z: float, width: float, height: float, frame: Color) -> void:
	_detail(origin,yaw,Vector3(px,py,z),Vector3(width+0.17,height+0.15,0.10),frame)
	_detail(origin,yaw,Vector3(px,py,z+0.06),Vector3(width,height,0.09),WINDOW)
	_detail(origin,yaw,Vector3(px-width*0.22,py+height*0.13,z+0.112),Vector3(width*0.39,height*0.68,0.05),Color("#90a8a8"))
	_detail(origin,yaw,Vector3(px,py,z+0.142),Vector3(0.075,height,0.06),frame)
	_detail(origin,yaw,Vector3(px,py-height*0.03,z+0.143),Vector3(width,0.075,0.06),frame)
	_detail(origin,yaw,Vector3(px,py-height/2-0.14,z+0.1),Vector3(width+0.26,0.11,0.25),frame)

func _sign(origin: Vector3, yaw: float, local_pos: Vector3, width: float, text: String, bg: Color) -> void:
	_detail(origin,yaw,local_pos,Vector3(width,0.68,0.16),bg)
	var label := Label3D.new()
	label.text = text
	label.font_size = 40
	label.pixel_size = 0.015
	label.outline_size = 1
	label.modulate = Color("#fff8df")
	label.outline_modulate = Color("#51463d")
	label.shaded = false
	label.position = _local(origin,yaw,local_pos+Vector3(0,0,0.105))
	label.rotation.y = yaw
	add_child(label)

func _gable_roof(origin: Vector3, yaw: float, w: float, d: float, h: float, rise: float, roof: Color, wall: Color) -> void:
	var run := w*0.5+0.55
	var slope := atan2(rise,run)
	var tile_span := sqrt(run*run+rise*rise)
	_detail(origin,yaw,Vector3(0,h+rise*0.5,0),Vector3(w,rise,d),wall,Vector3.ZERO,"prism")
	for side: float in [-1.0,1.0]:
		_detail(origin,yaw,Vector3(side*run*0.5,h+rise*0.52,0),Vector3(tile_span+0.13,0.24,d+1.2),roof,Vector3(0,0,-side*slope))
		# Fine raised tile ribs along roof length; give genuinely terraced silhouette.
		for j in range(1,5):
			var t := j/5.0
			_detail(origin,yaw,Vector3(side*run*t,h+rise*(1.0-t)+0.16,0),Vector3(0.08,0.095,d+1.21),roof.lightened(0.10))
		_detail(origin,yaw,Vector3(side*run,h+0.16,0),Vector3(0.23,0.25,d+1.32),roof.darkened(0.20))
	_detail(origin,yaw,Vector3(0,h+rise+0.18,0),Vector3(0.34,0.32,d+1.38),roof.darkened(0.12))
	# Timber fascia on the exposed gable.
	for side: float in [-1.0,1.0]:
		_detail(origin,yaw,Vector3(side*run*0.5,h+rise*0.5,d*0.5+0.59),Vector3(tile_span+0.1,0.14,0.16),roof.darkened(0.20),Vector3(0,0,-side*slope))

func _mailbox(origin: Vector3, yaw: float, pos: Vector3, tint: Color = Color("#ca605d")) -> void:
	_detail(origin,yaw,pos+Vector3(0,0.51,0),Vector3(0.12,1.02,0.12),INK)
	_detail(origin,yaw,pos+Vector3(0,1.23,0),Vector3(0.69,0.58,0.55),tint)
	_detail(origin,yaw,pos+Vector3(0,1.50,0),Vector3(0.70,0.13,0.56),tint.lightened(0.08))
	_detail(origin,yaw,pos+Vector3(0,1.31,0.295),Vector3(0.44,0.08,0.04),Color("#4b4141"))
	_detail(origin,yaw,pos+Vector3(0,1.10,0.295),Vector3(0.21,0.11,0.035),WHITE)

func _house(origin: Vector3, yaw: float, w: float, d: float, h: float, wall: Color, roof: Color, variant: int, sign_text: String = "", sign_color: Color = Color("#b86059")) -> void:
	var frame := TIMBER if variant%3 == 0 else INK
	var accent := wall.darkened(0.22) if sign_text.is_empty() else sign_color
	var fz := d*0.5
	# Foundation is raised visually, only the building footprint has collision.
	_detail(origin,yaw,Vector3(0,0.19,0),Vector3(w+0.38,0.38,d+0.38),Color("#b9aa98"))
	_detail(origin,yaw,Vector3(0,0.38+h*0.5,0),Vector3(w,h,d),wall)
	_collide(origin+Vector3(0,h*0.5+0.38,0),Vector3(w,h+0.56,d),yaw)
	_detail(origin,yaw,Vector3(0,h*0.46,fz+0.04),Vector3(w,0.16,0.17),accent)
	for side: float in [-1.0,1.0]:
		_detail(origin,yaw,Vector3(side*(w*0.5-0.12),h*0.5+0.38,fz+0.045),Vector3(0.21,h,0.18),frame)
	# Two very different roof families: traditional pitched and modern low shed.
	if variant % 5 == 4 and sign_text.is_empty():
		_detail(origin,yaw,Vector3(0,h+0.48,0),Vector3(w+0.82,0.26,d+0.82),roof)
		_detail(origin,yaw,Vector3(0,h+0.75,-d*0.42),Vector3(w+0.35,0.55,0.2),roof.darkened(0.1))
		for side: float in [-1.0,1.0]:
			_detail(origin,yaw,Vector3(side*w*0.5,h+0.68,0),Vector3(0.2,0.4,d+0.65),roof)
	else:
		_gable_roof(origin,yaw,w,d,h+0.34,1.55 if h<6.0 else 2.1,roof,wall.darkened(0.025))
	# Architecture varies by district: lattice screens, wood-timber lower walls,
	# traditional crossbeams and compact balconies give different silhouettes.
	if sign_text.is_empty():
		if variant % 3 == 0:
			for j in range(1,5):
				_detail(origin,yaw,Vector3(0,0.42+j*0.31,fz+0.025),Vector3(w-0.44,0.07,0.045),wall.darkened(0.22))
			for px: float in [-w*0.30,0.0,w*0.30]:
				_detail(origin,yaw,Vector3(px,h-0.72,fz+0.085),Vector3(0.12,1.03,0.12),frame)
		elif variant%3 == 1:
			for side: float in [-1.0,1.0]:
				for j in range(4):
					_detail(origin,yaw,Vector3(side*(w/2.0-0.43),1.0+j*0.52,fz+0.045),Vector3(0.54,0.28,0.08),accent.lightened(0.14))
		else:
			var ledge := h*0.53 if h>5.8 else 3.24
			_detail(origin,yaw,Vector3(w*0.23,ledge,fz+0.44),Vector3(2.56,0.17,0.92),roof)
			if h>5.8:
				_detail(origin,yaw,Vector3(w*0.23,ledge+0.79,fz+0.87),Vector3(2.48,0.13,0.13),frame)
				for j in range(5):
					_detail(origin,yaw,Vector3(w*0.23+(j-2)*0.55,ledge+0.40,fz+0.87),Vector3(0.11,0.78,0.11),frame)
	# Recessed-looking front door with lintel and side windows.
	_detail(origin,yaw,Vector3(-w*.18,1.68,fz+0.07),Vector3(1.53,2.57,0.14),frame)
	_detail(origin,yaw,Vector3(-w*.18,1.6,fz+0.158),Vector3(1.25,2.34,0.09),accent)
	_detail(origin,yaw,Vector3(-w*.18,2.06,fz+0.218),Vector3(0.92,0.85,0.037),WINDOW)
	_detail(origin,yaw,Vector3(-w*.18+0.44,1.22,fz+0.23),Vector3(0.12,0.10,0.09),GOLD)
	_detail(origin,yaw,Vector3(-w*.18,0.22,fz+0.42),Vector3(2.05,0.28,1.04),Color("#c2b7a3"))
	_window(origin,yaw,w*.23,2.12,fz+0.05,1.9,1.50,frame)
	if h > 5.8:
		for px: float in [-w*0.25,w*0.25]:
			_window(origin,yaw,px,h*0.72,fz+0.05,1.68,1.52,frame)
		_detail(origin,yaw,Vector3(0,h*0.55,fz+0.13),Vector3(w+0.04,0.14,0.29),frame)
	else:
		_detail(origin,yaw,Vector3(0,h-0.24,fz+0.04),Vector3(w,0.16,0.14),frame)
	# Side wall windows: rotate local building frame by ±90 degrees.
	for side: float in [-1.0,1.0]:
		var side_origin := _local(origin,yaw,Vector3(side*w*0.5,0,0))
		_window(side_origin,yaw+side*PI/2,0.25,2.28,0.025,1.50,1.27,frame)
		if h > 5.8:
			_window(side_origin,yaw+side*PI/2,-1.15,h*0.71,0.025,1.44,1.30,frame)
		var side_yaw := yaw+side*PI/2
		# Side elevations are visible constantly on rides, so give them rhythm.
		_detail(side_origin,side_yaw,Vector3(0,.70,.038),Vector3(d-.15,.15,.08),frame.lightened(.12))
		_detail(side_origin,side_yaw,Vector3(0,h-.12,.052),Vector3(d-.12,.12,.10),frame)
		_detail(side_origin,side_yaw,Vector3(-d*.36,h*.5,.04),Vector3(.14,h-.12,.10),frame)
		_detail(side_origin,side_yaw,Vector3(d*.36,h*.5,.04),Vector3(.14,h-.12,.10),frame)
		if variant%2==0:
			for j in range(3):
				_detail(side_origin,side_yaw,Vector3(0,1.05+j*.32,.05),Vector3(d-.3,.06,.06),wall.darkened(.20))
		else:
			_detail(side_origin,side_yaw,Vector3(d*.25,1.12,.21),Vector3(1.3,.72,.35),wall.darkened(.24))
			for j in range(3):
				_detail(side_origin,side_yaw,Vector3(d*.25,0.94+j*.17,.405),Vector3(.98,.055,.035),INK)
		if not sign_text.is_empty():
			_detail(side_origin,side_yaw,Vector3(0,3.36,.2),Vector3(minf(d*.55,4.0),.36,.34),sign_color)
			_detail(side_origin,side_yaw,Vector3(0,3.36,.395),Vector3(minf(d*.50,3.6),.09,.04),GOLD)
	if not sign_text.is_empty():
		# Striped fabric awning, distinct street-level storefront.
		var awn := minf(w-0.55,7.5)
		for i in range(9):
			var xa := (i-4)*awn/9.0
			var clr := sign_color if i%2 == 0 else WHITE
			_detail(origin,yaw,Vector3(xa,3.18,fz+0.77),Vector3(awn/9.0+0.012,0.10,1.48),clr,Vector3(0.14,0,0))
			_detail(origin,yaw,Vector3(xa,2.98,fz+1.49),Vector3(awn/9+0.01,0.25,0.08),clr)
		_sign(origin,yaw,Vector3(0,3.87,fz+0.08),minf(w-0.9,5.7),sign_text,sign_color.darkened(0.17))
		for px: float in [-w*0.36,w*0.36]:
			_planter(_local(origin,yaw,Vector3(px,0,fz+1.5)),false)
	else:
		# Norén / canopy and flower boxes evoke modest timber homes.
		_detail(origin,yaw,Vector3(-w*.18,3.05,fz+0.58),Vector3(2.5,0.16,1.25),roof,Vector3(0.16,0,0))
		_detail(origin,yaw,Vector3(w*.23,1.16,fz+0.25),Vector3(2.0,0.38,0.48),Color("#a77f63"))
		for dx: float in [-0.65,0.0,0.65]:
			_ball(_local(origin,yaw,Vector3(w*.23+dx,1.45,fz+0.28)),Vector3(0.54,0.44,0.51),Color("#82a96e"))
		_mailbox(origin,yaw,Vector3(w*0.40,0,fz+0.90), accent.lightened(0.06))
	# Path from door to sidewalk, low front stones.
	_detail(origin,yaw,Vector3(-w*.18,0.052,fz+1.4),Vector3(2.05,0.05,2.70),Color("#d5c7b0"))

func _delivery(id: String, display_name: String, x: float, z: float, district: int = 0) -> void:
	var node := Marker3D.new()
	node.name = "Delivery_"+id
	node.position = Vector3(x,0,z)
	node.set_meta("delivery_id",id)
	node.set_meta("delivery_name",display_name)
	node.set_meta("display_name",display_name)
	node.set_meta("district",district)
	node.add_to_group("delivery_point")
	add_child(node)
	delivery_points.append(node)

func _place_house(road_x: float, side: float, z: float, serial: int) -> void:
	# Facing each longitudinal road; every delivery marker is on the asphalt,
	# and nearest solid architecture is well outside the stop radius.
	var yaw := -side*PI/2
	var origin := Vector3(road_x+side*13.35,0,z)
	var landmark := ""
	var display_name := ""
	var id := ""
	var color := Color("#b86059")
	if road_x == 0.0 and side < 0.0 and z == -96.0:
		landmark = "SAKURA POST"
		color = Color("#c85e5a")
	elif road_x == 0.0 and side > 0.0 and z == -71.0:
		landmark = "PETAL CAFE"; id = "petal_cafe"; display_name = "Кафе «Лепесток»"; color = Color("#6f9c85")
	elif road_x == -45.0 and side > 0.0 and z == -41.0:
		landmark = "BAKERY"; id = "morning_bakery"; display_name = "Пекарня «Утро»"; color = Color("#bf8a54")
	elif road_x == 45.0 and side < 0.0 and z == -16.0:
		landmark = "FLOWERS"; id = "flower_shop"; display_name = "Цветочный магазин"; color = Color("#bb7199")
	elif road_x == 0.0 and side < 0.0 and z == -16.0:
		landmark = "BOOKS"; id = "bookshop"; display_name = "Книжная лавка"; color = Color("#597b91")
	elif road_x == 45.0 and side > 0.0 and z == 39.0:
		landmark = "RIVER TEA"; id = "river_tea"; display_name = "Чайная у канала"; color = Color("#7b9c6c")
	elif road_x == -45.0 and side < 0.0 and z == 39.0:
		landmark = "CYCLE"; id = "cycle_shop"; display_name = "Веломастерская"; color = Color("#658d9f")
	elif road_x == 0.0 and side > 0.0 and z == 94.0:
		landmark = "SWEETS"; id = "sweets"; display_name = "Лавка сладостей"; color = Color("#de8c91")
	elif road_x == 45.0 and side > 0.0 and z == -71.0:
		landmark = "ART STUDIO"; id = "art_studio"; display_name = "Художественная студия"; color = Color("#9b8266")
	elif road_x == 0.0 and side > 0.0 and z == 14.0:
		id = "blue_house"; display_name = "Голубой дом"
	elif road_x == -45.0 and side > 0.0 and z == 69.0:
		id = "cedar_house"; display_name = "Кедровый дом"
	var w := _rng.randf_range(7.4,10.6)
	var depth := _rng.randf_range(6.8,9.0)
	var h := _rng.randf_range(4.35,5.25) if serial%3 != 0 else _rng.randf_range(6.35,7.5)
	var wall: Color = WALLS[serial%WALLS.size()]
	var roof: Color = ROOFS[(serial+2)%ROOFS.size()]
	if not landmark.is_empty():
		w = 10.6 if landmark != "SAKURA POST" else 12.8
		depth = 8.8 if landmark != "SAKURA POST" else 10.4
		h = 4.9
		wall = Color("#f0dfc1")
		roof = color.darkened(0.38)
	if id == "blue_house":
		wall = Color("#b8d0d7"); roof = Color("#4d647c")
	# Each home has a planted lot with grass and a natural stone threshold.
	var lot_x := origin.x + side * 2.5
	_surface_rect(lot_x-8.0,lot_x+8.0,z-10.5,z+10.5,0.027,0.04,GRASS.darkened(float(serial%4)*0.035))
	_house(origin,yaw,w,depth,h,wall,roof,serial,landmark,color)
	if not id.is_empty():
		var marker_x := road_x + side*(_road_half(road_x)-1.55)
		_delivery(id,display_name,marker_x,z)
		# Visible original postal receptacle beside each landmark.
		_mailbox(origin,yaw,Vector3(w*0.38,0,depth*0.5+1.70),Color("#cb6660"))
	# Rear garden, shrubs and a tree, no additional collider in delivery shoulder.
	var rear := origin+Vector3(side*7.5,0,-w*0.42)
	if absf(rear.x) < 75.0:
		_tree(rear,size_scale(0.74,1.12),serial%3 != 1)
	_planter(origin + Vector3(side*3.5,0,w*0.5+1.2), true)

func size_scale(lo: float, hi: float) -> float:
	return _rng.randf_range(lo,hi)

func _make_neighborhood() -> void:
	var n := 0
	for x: float in ROAD_X:
		for side: float in [-1.0,1.0]:
			for z: float in [-96.0,-71.0,-41.0,-16.0,14.0,39.0,69.0,94.0]:
				# One block opens into a blossom park instead of another residence.
				if x == 0.0 and side < 0.0 and z in [69.0,94.0]:
					continue
				_place_house(x,side,z,n)
				n += 1
	_make_park(Vector3(-17,0,82))
	_delivery("sakura_park","Сад сакуры",-3.95,82.0)

func _tree(p: Vector3, scale: float = 1.0, blossom: bool = true) -> void:
	var trunk_color := Color("#846859") if blossom else Color("#726158")
	var h := 3.3 * scale
	var tip := p+Vector3(0.18*scale,h,0)
	_segment(p,tip,0.49*scale,trunk_color)
	for off: Vector3 in [Vector3(-1.05,0.6,-0.33),Vector3(0.88,0.8,0.68),Vector3(0.03,1.4,-0.70)]:
		_segment(p+Vector3(0,h*0.58,0),tip+off*scale,0.26*scale,trunk_color)
	var crown := p+Vector3(0,h+0.9*scale,0)
	if blossom:
		# Faceted overlapping bloom clusters; varied local tones give volume.
		for i in range(13):
			var angle := TAU*i/12.0
			var r := 0.0 if i == 12 else _rng.randf_range(0.75,1.65)
			var pos := crown+Vector3(cos(angle)*r,_rng.randf_range(-0.22,0.65)+(0.60 if i==12 else 0.0),sin(angle)*r)*scale
			var s := _rng.randf_range(1.45,2.25)*scale
			_ball(pos,Vector3(s,s*0.87,s*0.92),PINKS[i%PINKS.size()])
		for i in range(19):
			var a := _rng.randf_range(0,TAU)
			var rr := _rng.randf_range(0.75,2.9)*scale
			_box(p+Vector3(cos(a)*rr,0.072,sin(a)*rr),Vector3(0.13,0.019,0.10),PINKS[i%PINKS.size()],a)
	else:
		for i in range(6):
			var a := TAU*i/5.0
			var rr := 0.0 if i == 5 else 0.9
			_ball(crown+Vector3(cos(a)*rr,0.65 if i==5 else 0.0,sin(a)*rr)*scale,Vector3(2.25,2.0,2.25)*scale,Color("#729b71").lightened(i*0.035))

func _planter(p: Vector3, flowers: bool) -> void:
	_box(p+Vector3(0,0.30,0),Vector3(0.86,0.60,0.86),Color("#a38875"))
	_ball(p+Vector3(0,0.87,0),Vector3(0.95,0.78,0.92),Color("#82a76f"))
	if flowers:
		for off: Vector3 in [Vector3(-0.27,1.13,-0.13),Vector3(0.21,1.15,-0.20),Vector3(0.13,1.16,0.22)]:
			_ball(p+off,Vector3(0.20,0.18,0.2),ROSE)

func _lamp(p: Vector3) -> void:
	_segment(p,p+Vector3(0,4.0,0),0.13,INK)
	_box(p+Vector3(0,0.18,0),Vector3(0.40,0.36,0.40),INK)
	_box(p+Vector3(0,3.98,0),Vector3(0.56,0.62,0.56),INK)
	_box(p+Vector3(0,4.0,0),Vector3(0.44,0.49,0.44),GOLD)
	_box(p+Vector3(0,4.33,0),Vector3(0.69,0.17,0.69),INK)

func _bench(p: Vector3, yaw: float = 0.0) -> void:
	for sx: float in [-0.75,0.75]:
		_detail(p,yaw,Vector3(sx,0.30,0),Vector3(0.16,0.60,0.38),INK)
		_detail(p,yaw,Vector3(sx,0.92,-0.32),Vector3(0.12,1.18,0.12),INK)
	for k: float in [-0.20,0,0.20]:
		_detail(p,yaw,Vector3(0,0.63,k),Vector3(2.02,0.12,0.16),Color("#b28d69"))
	for yy: float in [0.94,1.16]:
		_detail(p,yaw,Vector3(0,yy,-0.30),Vector3(2.02,0.13,0.13),Color("#b28d69"))

func _make_street_furniture() -> void:
	for x: float in ROAD_X:
		var half := _road_half(x)
		for side: float in [-1.0,1.0]:
			for z in range(-101,105,18):
				if _near_cross(z,ROAD_Z,10):
					continue
				var p := Vector3(x + side*(half+2.65),0,z)
				# Alternating trees and lamps; all off the road shoulder.
				if (z+101)%36 == 0:
					_tree(p, size_scale(0.83,1.08),true)
				else:
					_lamp(p)
			for z: float in [-85.0,-27.0,27.0,85.0]:
				_bench(Vector3(x+side*(half+2.95),0,z),PI*0.5 if side<0 else -PI*0.5)
	# Planted curbside beds alternate airy blossom trees and golden shrubs.
	for x: float in ROAD_X:
		for side: float in [-1.0,1.0]:
			for zz: float in [-93.0,-65.0,-37.0,-9.0,20.0,46.0,75.0,101.0]:
				if _near_cross(zz, ROAD_Z, 9.0):
					continue
				var p := Vector3(x+side*(_road_half(x)+2.74),0,zz)
				_box(p+Vector3(0,0.11,0),Vector3(0.75,0.20,2.40),Color("#b2a18a"))
				_box(p+Vector3(0,0.23,0),Vector3(0.64,0.10,2.25),Color("#745f44"))
				for j in range(5):
					var q := p+Vector3(0,0.36,(j-2)*0.39)
					_ball(q,Vector3(0.55,0.43,0.48),Color("#65975e"))
					_ball(q+Vector3(0.03,0.25,0),Vector3(0.30,0.20,0.30),PINKS[(j+int(absf(zz)))%PINKS.size()] if j%2==0 else GOLD)
	# Street bollards lining ends, decorative only.
	for z: float in [-105.0,105.0]:
		for x in range(-86,75,7):
			if not _near_cross(x,ROAD_X,7):
				_segment(Vector3(x,0,z),Vector3(x,0.85,z),0.18,Color("#a79581"))
	# A few original vending cabinets near sidewalks.
	for p: Vector3 in [Vector3(-30,0,-72),Vector3(31,0,27),Vector3(14,0,69)]:
		_box(p+Vector3(0,1.05,0),Vector3(1.1,2.1,0.76),Color("#638d98"))
		_box(p+Vector3(0,1.46,0.398),Vector3(0.86,1.0,0.045),WINDOW)
		for i in range(3):
			for j in range(3):
				_box(p+Vector3(-0.27+i*0.27,1.16+j*0.26,0.43),Vector3(0.17,0.2,0.04),PINKS[(i+j)%PINKS.size()])
		_box(p+Vector3(0,0.40,0.40),Vector3(0.62,0.19,0.07),INK)

func _make_park(p: Vector3) -> void:
	_surface_rect(p.x-10,p.x+10,p.z-20,p.z+20,0.05,0.08,GRASS)
	_surface_rect(p.x-1.45,p.x+1.45,p.z-19,p.z+19,0.062,0.06,PAVEMENT)
	_surface_rect(p.x-9,p.x+9,p.z-1.35,p.z+1.35,0.065,0.06,PAVEMENT)
	# Stone path to a peaceful pavilion; its footprint is solid.
	var center := p+Vector3(-4,0,-4)
	_box(center+Vector3(0,0.25,0),Vector3(5.2,0.5,5.2),Color("#b9aa92"))
	for px: float in [-2.0,2.0]:
		for pz: float in [-2.0,2.0]:
			_box(center+Vector3(px,1.8,pz),Vector3(0.25,3.4,0.25),Color("#9a6859"))
	_put("cone",center+Vector3(0,3.95,0),Vector3(7.0,2.2,7.0),Color("#476473"))
	_put("cone",center+Vector3(0,5.15,0),Vector3(1.0,0.65,1.0),GOLD)
	_collide(center+Vector3(0,1.4,0),Vector3(4.4,2.8,4.4))
	for i in range(8):
		var zz := p.z - 15.5 + i*4.6
		_tree(Vector3(p.x+(6.2 if i%2==0 else -8.0),0,zz),size_scale(0.9,1.18),true)
	_bench(p+Vector3(4,0,-5),PI/2)
	_bench(p+Vector3(4,0,8),PI/2)
	# Small Japanese-inspired ornamental stone lanterns and flower border.
	for off: Vector3 in [Vector3(-5,0,10),Vector3(5,0,14)]:
		var q := p+off
		_box(q+Vector3(0,0.17,0),Vector3(0.74,0.34,0.74),CURB)
		_segment(q+Vector3(0,0.2,0),q+Vector3(0,1.22,0),0.27,Color("#988c81"))
		_box(q+Vector3(0,1.34,0),Vector3(0.65,0.62,0.65),Color("#978e83"))
		_put("cone",q+Vector3(0,1.82,0),Vector3(1.0,0.60,1.0),CURB)
		_box(q+Vector3(0,1.37,0.34),Vector3(0.27,0.28,0.045),GOLD)

func _make_canalside() -> void:
	# Railings prevent rolling into the water; leave exactly three bridge openings.
	var intervals := [[-110.0,-62.0],[-48.0,-7.0],[7.0,48.0],[62.0,103.0]]
	for x: float in [75.8,84.2]:
		for ab: Array in intervals:
			var za: float = ab[0]; var zb: float = ab[1]
			_box(Vector3(x,0.88,(za+zb)*0.5),Vector3(0.14,0.16,zb-za),TIMBER)
			_box(Vector3(x,0.42,(za+zb)*0.5),Vector3(0.12,0.13,zb-za),TIMBER)
			for z in range(ceili(za),floori(zb)+1,4):
				_box(Vector3(x,0.55,z),Vector3(0.23,1.10,0.23),TIMBER)
			_collide(Vector3(x,0.55,(za+zb)*0.5),Vector3(0.3,1.1,zb-za))
	for z: float in ROAD_Z:
		for side: float in [-1.0,1.0]:
			var zz := z+side*6.75
			_box(Vector3(80,0.90,zz),Vector3(8.7,0.18,0.16),Color("#8d7161"))
			for xx: float in [76.2,78.7,81.3,83.8]:
				_box(Vector3(xx,0.54,zz),Vector3(0.26,1.08,0.26),TIMBER)
			_collide(Vector3(80,0.56,zz),Vector3(8.8,1.12,0.22))
	# Water highlights, no shader or animation dependencies.
	for z in range(-106,110,5):
		if not _near_cross(z,ROAD_Z,7.8):
			var x := _rng.randf_range(77.2,82.6)
			_box(Vector3(x,-0.465,z),Vector3(_rng.randf_range(0.5,1.8),0.012,0.11),Color("#b0d5cb"))
	# Scenic side walkway and original vermilion garden gate.
	var gate := Vector3(69.7,0,81.5)
	for side: float in [-1.0,1.0]:
		_box(gate+Vector3(side*1.55,1.65,0),Vector3(0.32,3.3,0.36),Color("#ba6552"))
		_box(gate+Vector3(side*1.55,0.22,0),Vector3(0.56,0.44,0.53),INK)
	_box(gate+Vector3(0,3.03,0),Vector3(3.76,0.25,0.37),Color("#ba6552"))
	_box(gate+Vector3(0,3.48,0),Vector3(4.16,0.26,0.58),Color("#b46b57"))
	_box(gate+Vector3(0,3.67,0),Vector3(4.42,0.18,0.70),INK)
	_box(gate+Vector3(0,3.27,0),Vector3(0.22,0.42,0.22),Color("#ba6552"))

	for zz: float in [-88,-29,31,88]:
		_tree(Vector3(72.6,0,zz),0.95,true)
		_bench(Vector3(72.4,0,zz+3.4),-PI/2)
		_lamp(Vector3(73.4,0,zz-4.0))

func _make_background() -> void:
	# Mountains frame the inland districts; open water on the eastern horizon.
	for data in [
		[Vector3(-265,-10,-170),Vector3(115,65,140),Color("#859d8d")],
		[Vector3(-285,-10,18),Vector3(98,72,220),Color("#799a8b")],
		[Vector3(-285,-12,193),Vector3(98,65,190),Color("#92ad98")],
		[Vector3(-165,-10,341),Vector3(195,75,115),Color("#7f9f91")],
		[Vector3(15,-14,350),Vector3(195,87,130),Color("#a1b7a8")],
		[Vector3(153,-12,334),Vector3(140,65,115),Color("#8aad9c")]
	]:
		_ball(data[0],data[1],data[2])
	for x in range(-230,235,19):
		if not _near_cross(x,FULL_ROAD_X,8) and x < 225:
			_tree(Vector3(x,0,266),size_scale(.85,1.10),x%2==0)
	for z in range(-100,263,19):
		if not _near_cross(z,FULL_ROAD_Z,8):
			_tree(Vector3(-236,0,z),size_scale(.85,1.12),z%2==0)
	# A distant silhouette on the sea, entirely outside gameplay.
	_ball(Vector3(385,-2,175),Vector3(90,13,60),Color("#82a49f"))

func _make_spawn() -> void:
	var spawn := Marker3D.new()
	spawn.name = "PostOfficeSpawn"
	spawn.position = Vector3(0.0,0.0,-95.0)
	spawn.rotation.y = 0.0
	spawn.add_to_group("spawn_point")
	add_child(spawn)
	# The hub forecourt, red kerb and large mailbox are original postal landmark.
	for z: float in [-99.0,-96.0,-93.0]:
		_box(Vector3(-7.05,0.11,z),Vector3(0.22,0.15,1.3),Color("#c4615d"))
	_mailbox(Vector3(-8.4,0,-95),PI/2,Vector3.ZERO,Color("#bf5557"))

# --- New interconnected districts ---
func _street_strip(x: float, z0: float) -> void:
	var half := _road_half(x)
	_surface_rect(x-half,x+half,z0,NORTH,.033,.036,ASPHALT)
	for z in range(ceili(z0)+8,floori(NORTH),8):
		if not _near_cross(float(z),FULL_ROAD_Z,8.5):
			_box(Vector3(x,.041,z),Vector3(.14,.016,3.0),ROAD_DASH)
	for side: float in [-1.0,1.0]:
		var sx := x + side*(half+1.45)
		var start := z0
		var crossings: Array = FULL_ROAD_Z.duplicate()
		crossings.append(NORTH+6.0)
		for cross: float in crossings:
			if cross < start:
				continue
			var finish := minf(cross-6.5,NORTH)
			if finish > start:
				_surface_rect(sx-1.35,sx+1.35,start,finish,.09,.11,PAVEMENT)
				_box(Vector3(x+side*(half+.08),.10,(start+finish)/2.0),Vector3(.17,.14,finish-start),CURB)
				for z in range(ceili(start)+4,floori(finish),7):
					_box(Vector3(sx,.097,z),Vector3(2.5,.012,.035),CURB)
			start = maxf(start,cross+6.5)
			if start >= NORTH:
				break

func _cross_road(z: float, left: float, right: float, crossings: Array) -> void:
	# Leave a gap at each longitudinal asphalt intersection to avoid z-fighting.
	var start := left
	for cross: float in crossings:
		if cross >= left and cross < right:
			var finish := cross-_road_half(cross)
			if finish > start:
				_surface_rect(start,finish,z-4.5,z+4.5,.033,.036,ASPHALT)
			start = cross+_road_half(cross)
	if right > start:
		_surface_rect(start,right,z-4.5,z+4.5,.033,.036,ASPHALT)
	for x in range(ceili(left)+6,floori(right)-3,8):
		if not _near_cross(float(x),crossings,9.0):
			_box(Vector3(x,.042,z),Vector3(3.0,.015,.13),ROAD_DASH)
	for x: float in crossings:
		if x < left or x >= right:
			continue
		for side: float in [-1.0,1.0]:
			for i in range(-3,4):
				var off := i*.93
				_box(Vector3(x+off,.047,z+side*6.15),Vector3(.52,.013,2.15),WHITE)
				_box(Vector3(x+side*(_road_half(x)+1.5),.044,z+off),Vector3(2.1,.013,.52),WHITE)

func _make_expanded_streets() -> void:
	for x: float in FULL_ROAD_X:
		_street_strip(x,CORE_NORTH if x in ROAD_X else SOUTH)
	for z: float in ROAD_Z:
		_cross_road(z,WEST,CORE_WEST,[-195.0,-125.0])
		_cross_road(z,CORE_EAST,EAST,[125.0,195.0])
	for z: float in [110.0,165.0,220.0]:
		_cross_road(z,WEST,EAST,FULL_ROAD_X)
		_surface_rect(76.0,84.0,z-6.9,z+6.9,0.0,.64,Color("#bdb4a7"),true)
	for x: float in FULL_ROAD_X:
		for side: float in [-1.0,1.0]:
			for z in range(-97,260,20):
				if x in ROAD_X and z < 117:
					continue
				if _near_cross(float(z),FULL_ROAD_Z,11):
					continue
				var p := Vector3(x+side*(_road_half(x)+3.0),0,z)
				if (z+97)%60 == 0:
					_tree(p,size_scale(.8,1.03),x > -80 and x < 80)
				else:
					_lamp(p)
					if (z+97)%40 == 20:
						_bench(p+Vector3(0,0,3.5),PI/2)
	# Cycles of curb paint, pedestrian access and district direction signs.
	for p in [Vector3(-90,0,7.4),Vector3(90,0,7.4),Vector3(9,0,116.8)]:
		_sign(p,0,Vector3(0,2.1,0),5.0,"ГОРОД • МАРШРУТЫ",Color("#547e8a"))
		_segment(p,p+Vector3(0,2.3,0),.15,INK)

func _make_north_canal() -> void:
	for x: float in [75.8,84.2]:
		for ab: Array in [[117.0,158.0],[172.0,213.0],[227.0,270.0]]:
			var lo: float = ab[0]
			var hi: float = ab[1]
			_box(Vector3(x,.86,(lo+hi)/2),Vector3(.16,.17,hi-lo),TIMBER)
			_box(Vector3(x,.42,(lo+hi)/2),Vector3(.14,.12,hi-lo),TIMBER)
			for z in range(ceili(lo),floori(hi)+1,4):
				_box(Vector3(x,.55,z),Vector3(.24,1.1,.24),TIMBER)
			_collide(Vector3(x,.55,(lo+hi)/2),Vector3(.3,1.1,hi-lo))
	for z: float in [110.0,165.0,220.0]:
		for side: float in [-1.0,1.0]:
			var zz := z+side*6.75
			_box(Vector3(80,.91,zz),Vector3(8.7,.18,.16),TIMBER)
			_collide(Vector3(80,.55,zz),Vector3(8.8,1.12,.22))
			for xx: float in [76.2,78.7,81.3,83.8]:
				_box(Vector3(xx,.54,zz),Vector3(.26,1.08,.26),TIMBER)
	for z in range(117,270,5):
		if not _near_cross(float(z),FULL_ROAD_Z,8):
			_box(Vector3(_rng.randf_range(77,83),-.46,z),Vector3(_rng.randf_range(.5,1.8),.012,.10),Color("#b0d5cb"))

func _district_home(x: float, z: float, side: float, district: int, index: int, id: String, display_name: String, sign_text: String) -> void:
	var origin := Vector3(x+side*15.0,0,z)
	var yaw := -side*PI/2.0
	var wall: Color = WALLS[(index+district)%WALLS.size()]
	var roof: Color = ROOFS[(index*3+district)%ROOFS.size()]
	var accent: Color = [Color("#a86980"),Color("#be775d"),Color("#547f99")][district-1]
	var width := _rng.randf_range(9.0,12.8)
	var depth := _rng.randf_range(8.0,11.0)
	var height := 4.8 if index%3 != 0 else 6.7
	if district == 1:
		wall = Color("#f1ded0").lerp(wall,.45)
	elif district == 2:
		wall = Color("#ddbd98").lerp(wall,.40)
		roof = Color("#665b5c").lerp(roof,.35)
	else:
		wall = Color("#ede5cf").lerp(wall,.45)
		roof = Color("#4f7291").lerp(roof,.30)
	_surface_rect(origin.x-7.5,origin.x+7.5,z-9,z+9,.028,.05,GRASS.darkened((index%3)*.04))
	_house(origin,yaw,width,depth,height,wall,roof,index,sign_text,accent)
	_mailbox(origin,yaw,Vector3(width*.36,0,depth*.5+1.35),Color("#ca605d"))
	_delivery(id,display_name,x+side*(_road_half(x)-1.55),z,district)
	# Distinct streetscape per district: blossom beds, hanging timber lintels, or coastal bollards.
	if district == 1:
		_tree(origin+Vector3(side*7.1,0,6.2),size_scale(.75,.96),true)
		_planter(origin+Vector3(-side*6.3,0,-5.3),true)
	elif district == 2:
		for j in range(3):
			_detail(origin,yaw,Vector3((j-1)*1.6,3.15,depth*.5+.22),Vector3(.85,.58,.18),accent)
		_box(origin+Vector3(side*6.5,.15,6.5),Vector3(2.7,.3,1.8),TIMBER)
	else:
		for j in range(3):
			_segment(origin+Vector3(-side*6.6,0,(j-1)*2.8),origin+Vector3(-side*6.6,.78,(j-1)*2.8),.20,Color("#658c99"))
		_bench(origin+Vector3(side*6,0,6.5),PI/2)

func _make_districts() -> void:
	var north := [
		["garden_inn","Гостиница «Сад»","ГОСТИНИЦА"],["shrine_office","Дом смотрителя храма","ХРАМ"],
		["orchid_house","Дом орхидей",""],["garden_library","Садовая библиотека","БИБЛИОТЕКА"],
		["music_school","Музыкальная школа","МУЗЫКА"],["hill_clinic","Клиника на холме","КЛИНИКА"],
		["cherry_tea","Вишнёвая чайная","ЧАЙ"],["bird_house","Дом птиц",""],
		["garden_studio","Садовая мастерская","АТЕЛЬЕ"],["paper_house","Дом оригами",""],
		["lotus_gallery","Галерея «Лотос»","ГАЛЕРЕЯ"],["seed_shop","Лавка семян","СЕМЕНА"]]
	var west := [
		["old_clock","Часовая мастерская","ЧАСЫ"],["clay_shop","Гончарная лавка","КЕРАМИКА"],
		["market_tea","Чайный рынок","ЧАЙ"],["paper_shop","Магазин бумаги","БУМАГА"],
		["wood_carver","Дом резчика",""],["lantern_shop","Лавка фонарей","ФОНАРИ"],
		["market_inn","Рыночная гостиница","ГОСТИНИЦА"],["tailor","Ателье портного","АТЕЛЬЕ"],
		["museum","Музей ремёсел","МУЗЕЙ"],["old_apothecary","Старая аптека","АПТЕКА"],
		["soba_house","Лапшичная","СОБА"],["clock_square","Дом у часов",""],
		["craft_school","Школа ремёсел","ШКОЛА"],["market_books","Старинные книги","КНИГИ"]]
	var east := [
		["harbor_office","Управление гавани","ПОРТ"],["fisher_house","Дом рыбака",""],
		["sea_cafe","Морское кафе","КАФЕ"],["shell_shop","Лавка ракушек","РАКУШКИ"],
		["boat_shop","Мастерская лодок","ЛОДКИ"],["blue_inn","Гостиница «Волна»","ВОЛНА"],
		["lighthouse_home","Дом смотрителя маяка","МАЯК"],["coast_library","Библиотека у моря","КНИГИ"],
		["fish_market","Рыбный рынок","РЫНОК"],["sea_gallery","Морская галерея","ГАЛЕРЕЯ"],
		["sailor_home","Дом моряка",""],["coast_school","Прибрежная школа","ШКОЛА"],
		["wave_tea","Чайная «Волна»","ЧАЙ"],["pearl_house","Жемчужный дом",""]]
	var i := 0
	for x: float in [0.0,45.0]:
		for side: float in [-1.0,1.0]:
			for z: float in [136.0,190.0,245.0]:
				var entry: Array = north[i]
				_district_home(x,z,side,1,i,entry[0],entry[1],entry[2])
				i += 1
	for district: int in [2,3]:
		i = 0
		var roads: Array = [-195.0,-125.0] if district == 2 else [125.0,195.0]
		var entries: Array = west if district == 2 else east
		for x: float in roads:
			for z: float in [-82.0,-27.0,27.0,82.0,137.0,192.0,247.0]:
				var entry: Array = entries[i]
				var side := -1.0 if i%2 == 0 else 1.0
				_district_home(x,z,side,district,i,entry[0],entry[1],entry[2])
				# Additional smaller residences on the opposite side, without fake delivery addresses.
				var p := Vector3(x-side*15.0,0,z)
				_house(p,side*PI/2,8.2,7.6,4.45,WALLS[(i+2)%WALLS.size()],ROOFS[(i+district)%ROOFS.size()],i)
				i += 1
	_make_garden_landmark(Vector3(-25,0,191))
	_make_market_landmark(Vector3(-159,0,28))
	_make_harbor_landmark(Vector3(226,0,-21))

func _make_garden_landmark(p: Vector3) -> void:
	# Compact shrine with layered roofs and an approach framed by torii and lanterns.
	_surface_rect(p.x-9,p.x+9,p.z-14,p.z+14,.042,.08,Color("#b9bd9a"))
	_surface_rect(p.x-2.2,p.x+2.2,p.z-14,p.z+13,.058,.07,PAVEMENT)
	for z: float in [-9.0,-4.0,1.0]:
		var g := p+Vector3(0,0,z)
		for sx: float in [-2.2,2.2]:
			_box(g+Vector3(sx,1.8,0),Vector3(.37,3.6,.41),Color("#a94e45"))
			_box(g+Vector3(sx,.21,0),Vector3(.55,.42,.55),INK)
			_collide(g+Vector3(sx,1.4,0),Vector3(.45,2.8,.45))
		_box(g+Vector3(0,3.40,0),Vector3(5.45,.28,.55),Color("#a94e45"))
		_box(g+Vector3(0,3.71,0),Vector3(5.85,.24,.72),INK)
	var shrine := p+Vector3(0,0,8.0)
	_box(shrine+Vector3(0,.4,0),Vector3(9,.8,7),CURB)
	_box(shrine+Vector3(0,2.15,0),Vector3(7.8,3.2,6),Color("#d6c6ab"))
	_collide(shrine+Vector3(0,2.15,0),Vector3(7.8,4.3,6))
	_gable_roof(shrine,0,8.8,7.1,4.0,2.0,Color("#43656b"),TIMBER)
	_gable_roof(shrine,0,5.1,4.6,5.5,1.55,Color("#43656b"),TIMBER)
	_sign(shrine,PI,Vector3(0,2.8,3.10),4.8,"САД САКУРЫ",Color("#8b5f54"))
	for j in range(5):
		_tree(p+Vector3(-7,0,-12+j*5.0),.94,true)
		_tree(p+Vector3(7,0,-12+j*5.0),.98,true)

func _make_market_landmark(p: Vector3) -> void:
	_surface_rect(p.x-10,p.x+10,p.z-15,p.z+14,.04,.07,PAVEMENT)
	for side: float in [-1.0,1.0]:
		for z: float in [-9.0,0.0,9.0]:
			var stall := p+Vector3(side*6,0,z)
			_box(stall+Vector3(0,.63,0),Vector3(3.5,1.26,2),TIMBER)
			for sx: float in [-1.5,1.5]:
				for sz: float in [-.9,.9]:
					_box(stall+Vector3(sx,1.9,sz),Vector3(.15,3.3,.15),TIMBER)
			for j in range(7):
				_box(stall+Vector3((j-3)*.54,3.55,0),Vector3(.56,.16,2.55),WHITE if j%2 else ROSE)
			for j in range(5):
				_ball(stall+Vector3((j-2)*.52,1.44,0),Vector3(.34,.34,.34),GOLD if j%2==0 else ROSE)
			_collide(stall+Vector3(0,.64,0),Vector3(3.5,1.28,2))
	# Clock tower: a strong orientation landmark visible from the streets.
	var tower := p+Vector3(0,0,11)
	_box(tower+Vector3(0,3.45,0),Vector3(3.3,6.9,3.3),Color("#dfcbb1"))
	_collide(tower+Vector3(0,3.4,0),Vector3(3.3,6.8,3.3))
	_put("cone",tower+Vector3(0,7.73,0),Vector3(4.9,1.8,4.9),Color("#516873"))
	for yaw: float in [0.0,PI,PI/2,-PI/2]:
		_detail(tower,yaw,Vector3(0,5.55,1.67),Vector3(1.7,1.7,.10),INK)
		_detail(tower,yaw,Vector3(0,5.55,1.74),Vector3(1.45,1.45,.05),WHITE)
		_detail(tower,yaw,Vector3(0,5.82,1.78),Vector3(.09,.56,.05),INK)
		_detail(tower,yaw,Vector3(.23,5.55,1.78),Vector3(.47,.09,.05),INK)

func _make_harbor_landmark(p: Vector3) -> void:
	_surface_rect(227,240,SOUTH,NORTH,.04,.08,Color("#c7c1ad"))
	# Promenade, stone sea wall, bollards and steps toward ornamental moored boats.
	_box(Vector3(239.2,.47,(SOUTH+NORTH)/2.0),Vector3(.9,.94,NORTH-SOUTH),Color("#c4b5a0"))
	_collide(Vector3(239.2,.53,(SOUTH+NORTH)/2.0),Vector3(.9,1.06,NORTH-SOUTH))
	for z in range(-101,264,15):
		_segment(Vector3(236.8,0,z),Vector3(236.8,.9,z),.24,INK)
		if z%30 == 19:
			_bench(Vector3(234,0,z),-PI/2)
			_lamp(Vector3(236,0,z-3.2))
		for j in range(3):
			_box(Vector3(250+j*6,-.43,z+j*1.6),Vector3(.9+j*.8,.013,1.65),Color("#c0dbdb"))
	for z: float in [-79.0,8.0,103.0,194.0]:
		var boat := Vector3(250,-.1,z)
		_box(boat,Vector3(3.2,.66,7.9),Color("#805b54"))
		_box(boat+Vector3(0,.38,0),Vector3(2.9,.20,7.6),Color("#e9d9b8"))
		_box(boat+Vector3(0,.85,-1),Vector3(2.2,1.12,2.65),WHITE)
		_box(boat+Vector3(0,1.1,.35),Vector3(1.65,.53,.06),WINDOW)
		_segment(boat+Vector3(0,.4,1.9),boat+Vector3(0,3.85,1.9),.16,TIMBER)
	# Beacon: red and ivory stacked tower, visible over harbour rooftops.
	for i in range(6):
		var height := 1.8
		var width := 5.5-float(i)*.29
		_put("cyl",p+Vector3(0,(i+.5)*height,0),Vector3(width,height+.035,width),WHITE if i%2 else Color("#bf5b52"))
	_collide(p+Vector3(0,5.4,0),Vector3(5.2,10.8,5.2))
	_put("cyl",p+Vector3(0,11.15,0),Vector3(5.75,.6,5.75),INK)
	_put("cyl",p+Vector3(0,12.0,0),Vector3(3.85,1.43,3.85),Color("#f6ce81"))
	_put("cone",p+Vector3(0,13.6,0),Vector3(5.9,1.85,5.9),Color("#a54f48"))

# A few subtle real moving 3D items; no scripts or physics on thousands of static props.
var _flags: Array[Node3D] = []
var _clock_time := 0.0

func _make_ambient_details() -> void:
	for p in [Vector3(-24,0,185),Vector3(-156,0,36),Vector3(230,0,-31),Vector3(70,0,80)]:
		_segment(p,p+Vector3(0,4.85,0),.12,INK)
		var pivot := Node3D.new()
		pivot.position = p+Vector3(0,4.58,0)
		add_child(pivot)
		_flags.append(pivot)
		for j in range(4):
			var panel := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(.38,.62,.045)
			panel.mesh = mesh
			var material := StandardMaterial3D.new()
			material.albedo_color = ROSE if j%2 else WHITE
			material.roughness = .9
			panel.material_override = material
			panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			panel.position = Vector3(.21+j*.37,-.28,0)
			pivot.add_child(panel)

func _process(delta: float) -> void:
	_clock_time += minf(delta,.1)
	for j in range(_flags.size()):
		var flag := _flags[j]
		flag.rotation.y = sin(_clock_time*.9+j)*.30
		for i in range(flag.get_child_count()):
			var panel := flag.get_child(i) as Node3D
			panel.rotation.y = sin(_clock_time*3.0+i*.65+j)*.18
	_animate_residents()

func _make_road_details() -> void:
	# A continuous sage-blue scooter lane along the road shoulders, broken at junctions.
	# The markings have no collision, and sit just above the existing carriageway.
	for x: float in FULL_ROAD_X:
		var half := _road_half(x)
		for side: float in [-1.0,1.0]:
			var start := SOUTH
			var crosses: Array = FULL_ROAD_Z.duplicate()
			crosses.append(NORTH+6.5)
			for cross: float in crosses:
				var end := minf(cross-9.0,NORTH)
				if end>start:
					var center := x+side*(half-.92)
					_surface_rect(center-.77,center+.77,start,end,.036,.008,Color("#527b81"))
					_put("box",Vector3(x+side*(half-1.73),.044,(start+end)*.5),Vector3(.10,.009,end-start),ROAD_DASH,Basis.IDENTITY,false)
					for z in range(ceili(start)+6,floori(end)-2,13):
						# Stencil: arrow + two short bars, avoiding illegible tiny text.
						var dir := side
						var ink := Color("#e8e5cb")
						_box(Vector3(center,.046,z),Vector3(.09,.008,.95),ink)
						_box(Vector3(center-.16,.046,z+dir*.38),Vector3(.11,.008,.47),ink,dir*.65)
						_box(Vector3(center+.16,.046,z+dir*.38),Vector3(.11,.008,.47),ink,-dir*.65)
						# Roadside rectangular drainage grates.
						var drain := Vector3(x+side*(half-.20),.044,z+3)
						_box(drain,Vector3(.28,.010,.54),INK)
						for bar in range(4):
							_box(drain+Vector3(0,.008,(bar-1.5)*.12),Vector3(.24,.010,.035),CURB)
				start = cross+9.0
				if start >= NORTH:
					break
		# Raised planters and café furniture positioned outside the clear shoulder.
		for z in range(-86,266,27):
			if _near_cross(float(z),FULL_ROAD_Z,13.0):
				continue
			var side := 1.0 if (z+86)%54==0 else -1.0
			var pos := Vector3(x+side*(half+3.4),0,z)
			_planter(pos,true)
			if (z+86)%54 ==0:
				var table := pos+Vector3(side*.8,0,2.6)
				_segment(table,table+Vector3(0,.9,0),.15,TIMBER)
				_put("cyl",table+Vector3(0,.91,0),Vector3(.9,.10,.9),Color("#a98c6d"))
				_segment(table+Vector3(0,.92,0),table+Vector3(0,2.77,0),.11,INK)
				_put("cone",table+Vector3(0,2.67,0),Vector3(2.35,.5,2.35),ROSE if x<80 else Color("#8eb9bc"))

# The completed letter-story leaves a little permanent festival in town.
# Built lazily once; callers can toggle without duplicating nodes or collision.
func set_celebration(enabled: bool) -> void:
	if is_instance_valid(_celebration_root):
		_celebration_root.visible = enabled
		return
	if not enabled:
		return
	var saved_batches := _batch
	_batch = {}
	var warm := StandardMaterial3D.new()
	warm.vertex_color_use_as_albedo = true
	# Warm-looking paper lanterns even without costly per-lantern omni lights.
	warm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Postal hub, the park approach, the shrine district and the market street.
	for arch: Vector3 in [Vector3(0,0,-88),Vector3(0,0,-77),Vector3(0,0,73),Vector3(0,0,91),Vector3(0,0,190),Vector3(-125,0,33),Vector3(195,0,33)]:
		var span := 7.8 if is_zero_approx(arch.x) else 6.6
		for side: float in [-1.0,1.0]:
			var footing := arch + Vector3(side*span,0,0)
			_segment(footing,footing+Vector3(0,5.65,0),.12,TIMBER)
			_box(footing+Vector3(0,.18,0),Vector3(.32,.36,.32),INK)
			_ball(footing+Vector3(0,5.7,0),Vector3(.24,.24,.24),GOLD)
		for i in range(11):
			var u := float(i)/10.0
			var v := float(i+1)/10.0
			var x := lerpf(-span,span,u)
			var height := 5.6 - sin(PI*u)*.72
			var p := arch+Vector3(x,height,0)
			if i<10:
				var next := arch+Vector3(lerpf(-span,span,v),5.6-sin(PI*v)*.72,0)
				_segment(p,next,.06,TIMBER)
			if i%2==1:
				var paper := Color("#ffcc90") if i%4==1 else Color("#f8919a")
				_segment(p,p-Vector3(0,.27,0),.05,TIMBER)
				_put("cyl",p-Vector3(0,.44,0),Vector3(.30,.12,.30),GOLD,Basis.IDENTITY,false)
				_ball(p-Vector3(0,.73,0),Vector3(.56,.60,.56),paper)
				_put("cyl",p-Vector3(0,1.02,0),Vector3(.28,.09,.28),TIMBER,Basis.IDENTITY,false)
				_segment(p-Vector3(0,1.04,0),p-Vector3(0,1.18,0),.06,ROSE)
	_celebration_root = _flush_batches("FestivalLanterns",warm)
	_batch = saved_batches

# Continuous, composed coastal scenery fills the old flat southern horizon.
# Everything is decorative and outside the playable collision boundary.
func _make_southern_coast() -> void:
	_surface_rect(-245,240,-139,-110,-.06,.32,Color("#7a9981"))
	_surface_rect(-249,249,-321,-139,-.42,.25,Color("#5d99ae"))
	_surface_rect(-249,249,-142,-136,-.14,.35,Color("#b5ab91"))
	_surface_rect(-242,242,-126,-116,.04,.20,Color("#af9b80"))
	for x in range(-242,239,5):
		_box(Vector3(x,.054,-121),Vector3(.045,.012,10.0),TIMBER)
	for a: Array in [[-242.0,-8.0],[8.0,242.0]]:
		_box(Vector3((a[0]+a[1])*.5,.78,-126.7),Vector3(a[1]-a[0],.13,.19),TIMBER)
		_box(Vector3((a[0]+a[1])*.5,.38,-126.7),Vector3(a[1]-a[0],.11,.13),INK)
	for x in range(-240,241,7):
		if abs(x)<8:
			continue
		_box(Vector3(x,.53,-126.7),Vector3(.20,1.04,.21),Color("#7e8a87"))
		if (x+240)%14==0 and not _near_cross(float(x),FULL_ROAD_X,8):
			_tree(Vector3(x,.0,-113.8),.87,x<60)
	# Tiered island landforms, cool in the distance and warmer in the foreground.
	for data: Array in [
		[Vector3(-137,-8,-267),Vector3(125,58,85),Color("#819ca0")],
		[Vector3(-67,-14,-286),Vector3(120,49,68),Color("#8ba6a6")],
		[Vector3(66,-11,-284),Vector3(135,58,67),Color("#72989b")],
		[Vector3(156,-13,-265),Vector3(126,49,71),Color("#739a91")],
		[Vector3(-125,-4,-208),Vector3(80,22,46),Color("#5b9184")],
		[Vector3(85,-6,-217),Vector3(92,35,56),Color("#608a7a")],
		[Vector3(157,-6,-206),Vector3(65,25,46),Color("#6c9582")]
	]:
		_put("ball",data[0],data[1],data[2],Basis.IDENTITY,false)
	for x in range(-216,238,12):
		for j in range(2):
			_box(Vector3(x+j*3,-.401,-145-j*12.0),Vector3(2.4+j,.008,.16),Color("#adcfce"))
	# A little pier and moored rowing boats, not reachable from the playable streets.
	_box(Vector3(18,-.05,-148),Vector3(4.5,.25,29.0),TIMBER)
	for side: float in [-1.0,1.0]:
		for j in range(5):
			_box(Vector3(18+side*1.85,-.22,-135-j*5.4),Vector3(.24,1.4,.24),TIMBER)
	for x: float in [-18.0,45.0]:
		var boat := Vector3(x,-.29,-152)
		_put("ball",boat,Vector3(2.0,.80,5.0),Color("#a36653"))
		_box(boat+Vector3(0,.36,0),Vector3(1.7,.10,3.5),Color("#d1b88b"))
		_segment(boat,boat+Vector3(0,3.25,0),.12,TIMBER)
		_put("prism",boat+Vector3(.60,2.0,0),Vector3(1.2,2.3,.08),WHITE)

# Distinct street-level rhythm in each district. All additions remain behind
# the sidewalks and outside intersection shoulders; no gameplay collision.
func _make_district_streetscapes() -> void:
	var garden_accent := Color("#a65e57")
	var old_accent := Color("#955447")
	var coast_accent := Color("#406e89")
	# Single distinctive tall gate markers at the district entrances.
	for entry: Array in [
		[Vector3(-10,0,119),garden_accent,"САДОВЫЕ ХОЛМЫ"],
		[Vector3(-135,0,-48),old_accent,"СТАРЫЙ ГОРОД"],
		[Vector3(135,0,-48),coast_accent,"МОРСКАЯ ГАВАНЬ"]
	]:
		var base: Vector3 = entry[0]
		var ink: Color = entry[1]
		for side: float in [-1.0,1.0]:
			_box(base+Vector3(side*2.9,1.7,0),Vector3(.28,3.4,.31),ink)
		_box(base+Vector3(0,3.4,0),Vector3(6.5,.38,.70),ink)
		_box(base+Vector3(0,3.71,0),Vector3(7.0,.22,.9),INK)
		_sign(base,PI,Vector3(0,2.99,-.08),5.6,str(entry[2]),ink)
	# Near each side street a little pocket garden, stall or maritime courtyard.
	# x = longitudinal lane axis; z = within a block, well away from the crossroad.
	for district: int in [1,2,3]:
		var roads: Array = [0.0,45.0] if district==1 else ([-195.0,-125.0] if district==2 else [125.0,195.0])
		var gardens: Array = [149.0,204.0,258.0] if district==1 else [-69.0,-14.0,41.0,96.0,151.0,206.0,261.0]
		for x: float in roads:
			for z: float in gardens:
				for side: float in [-1.0,1.0]:
					# Slots behind sidewalk stay clear of the actual riding lane and NPC paths.
					var p := Vector3(x+side*(_road_half(x)+5.2),0,z)
					if district==1:
						_make_garden_pocket(p,side)
					elif district==2:
						_make_market_pocket(p,side)
					else:
						_make_coast_pocket(p,side)
	# Secondary details on large plain side walls in every district.
	# These front-of-plot planters leave road and delivery anchors untouched.
	for x: float in ROAD_X:
		for z: float in [-82.0,-27.0,27.0,82.0]:
			for side: float in [-1.0,1.0]:
				var p := Vector3(x+side*(_road_half(x)+4.8),0,z)
				_make_hedge(p,3.2,Color("#6e9553"),side)

func _make_hedge(p: Vector3, length: float, hue: Color, side: float) -> void:
	_box(p+Vector3(side*.3,.22,0),Vector3(1.15,.44,length),Color("#8c826b"))
	for j in range(maxi(2,roundi(length/.73))):
		var z := (float(j)+.5)*.73-length*.5
		_ball(p+Vector3(side*.3,.64,z),Vector3(1.10,.87,.88),hue.darkened(.04*(j%3)))
		if j%2==0:
			_ball(p+Vector3(side*.21,1.04,z),Vector3(.23,.20,.24),ROSE)

func _make_garden_pocket(p: Vector3, side: float) -> void:
	_box(p+Vector3(side*1.3,.04,0),Vector3(4.3,.08,4.8),PAVEMENT.darkened(.15))
	_make_hedge(p+Vector3(side*.5,0,2.1),3.0,Color("#4a7b5d"),side)
	var base := p+Vector3(side*2.7,0,-.6)
	# Japanese stone lantern tucked in a moss pocket, tiered silhouette.
	_put("cyl",base+Vector3(0,.17,0),Vector3(.72,.34,.72),CURB)
	_put("cyl",base+Vector3(0,.62,0),Vector3(.30,.66,.30),Color("#a09d8d"))
	_box(base+Vector3(0,1.02,0),Vector3(.64,.19,.64),CURB)
	_box(base+Vector3(0,1.27,0),Vector3(.47,.36,.47),INK)
	_box(base+Vector3(0,1.27,side*.25),Vector3(.21,.23,.04),GOLD)
	_put("cone",base+Vector3(0,1.58,0),Vector3(.95,.35,.95),Color("#7d8879"))
	_tree(p+Vector3(side*4.0,0,-1.5),.70,true)

func _make_market_pocket(p: Vector3, side: float) -> void:
	var stand := p+Vector3(side*1.65,0,0)
	_box(stand+Vector3(0,.48,0),Vector3(1.9,.96,3.0),TIMBER)
	for sx: float in [-.84,.84]:
		for zz: float in [-1.37,1.37]:
			_box(stand+Vector3(sx,1.28,zz),Vector3(.12,2.56,.13),INK)
	for j in range(7):
		_box(stand+Vector3(0,2.58,(j-3)*.46),Vector3(2.45,.17,.48),Color("#c18e67") if j%2==0 else Color("#98625a"))
	for j in range(4):
		_put("cyl",stand+Vector3(-side*.32,1.14,(j-1.5)*.65),Vector3(.46,.32,.46),Color("#89634d") if j%2==0 else Color("#a5aa91"))
		_ball(stand+Vector3(-side*.32,1.39,(j-1.5)*.65),Vector3(.24,.20,.24),GOLD)
	# Pennant flags distinguish the old city even when looking along its road.
	for z: float in [-2.6,2.6]:
		var pole := stand+Vector3(-side*1.4,0,z)
		_segment(pole,pole+Vector3(0,3.15,0),.10,TIMBER)
		_box(pole+Vector3(side*.40,2.45,0),Vector3(.85,1.12,.07),Color("#ac5a4d"))
		_box(pole+Vector3(side*.4,2.12,-.05),Vector3(.63,.09,.035),GOLD)

func _make_coast_pocket(p: Vector3, side: float) -> void:
	# Deck boards, rope bollards and stacked fish crates make a working harbour.
	var dock := p+Vector3(side*2.15,.12,0)
	_box(dock,Vector3(4.0,.24,4.7),Color("#a18c6a"))
	for j in range(7):
		_box(dock+Vector3(0,.125,(j-3)*.63),Vector3(3.82,.020,.04),TIMBER)
	for i in range(3):
		var crate := dock+Vector3(side*.9,.42,(i-1)*1.39)
		_box(crate,Vector3(1.1,.54,1.12),Color("#7e9291"))
		_box(crate+Vector3(-side*.55,.05,0),Vector3(.05,.12,1.14),INK)
		for j in range(2):
			_ball(crate+Vector3(0,.38,(j-.5)*.38),Vector3(.72,.22,.31),Color("#84b0b6"))
		var bollard := dock+Vector3(-side*1.65,0,(i-1)*1.9)
		_segment(bollard,bollard+Vector3(0,.92,0),.19,coastal_paint(i))
		if i<2:
			_segment(bollard+Vector3(0,.73,0),bollard+Vector3(0,.73,1.9),.07,TIMBER)
	var pole := dock+Vector3(side*1.1,0,1.6)
	_segment(pole,pole+Vector3(0,3.0,0),.12,INK)
	_box(pole+Vector3(-side*.52,2.42,0),Vector3(1.05,.83,.06),Color("#496f91"))
	_box(pole+Vector3(-side*.52,2.42,-.04),Vector3(.88,.16,.04),WHITE)

func coastal_paint(i: int) -> Color:
	return Color("#587993") if i%2==0 else Color("#aac1bd")

# A handful of stylised original 3D townspeople animate only while nearby.
# There is no navigation/physics work and their movement never enters the road.
var _residents: Array[Dictionary] = []
var _resident_mats: Dictionary = {}

func _resident_part(parent: Node3D, kind: String, pos: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = _meshes[kind]
	part.position = pos
	part.scale = size
	var key := tint.to_html()
	if not _resident_mats.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = .91
		_resident_mats[key] = material
	part.material_override = _resident_mats[key]
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 64.0
	parent.add_child(part)
	return part

func _make_resident(p: Vector3, index: int, tint: Color, clothing: Color) -> void:
	var person := Node3D.new()
	person.position = p
	person.name = "Resident_%02d" % index
	add_child(person)
	var body := Node3D.new()
	person.add_child(body)
	var hair: Color = [Color("#403a34"),Color("#684d3b"),Color("#454343")][index%3]
	_resident_part(body,"cyl",Vector3(0,.99,0),Vector3(.45,.57,.35),clothing)
	_resident_part(body,"ball",Vector3(0,1.57,0),Vector3(.34,.39,.34),tint)
	_resident_part(body,"ball",Vector3(0,1.69,-.035),Vector3(.37,.25,.32),hair)
	_resident_part(body,"box",Vector3(.078,1.60,.163),Vector3(.035,.04,.024),INK)
	_resident_part(body,"box",Vector3(-.078,1.60,.163),Vector3(.035,.04,.024),INK)
	if index%3==0:
		_resident_part(body,"cyl",Vector3(0,1.75,0),Vector3(.49,.08,.49),Color("#a99a75"))
		_resident_part(body,"cyl",Vector3(0,1.84,0),Vector3(.30,.16,.30),Color("#a99a75"))
	else:
		_resident_part(body,"box",Vector3(.26,.84,-.018),Vector3(.18,.22,.18),Color("#9d7751"))
	var limbs: Array[Node3D] = []
	for side: float in [-1.0,1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side*.11,.74,0)
		body.add_child(leg)
		_resident_part(leg,"cyl",Vector3(0,-.28,0),Vector3(.16,.55,.18),Color("#4c5660"))
		_resident_part(leg,"box",Vector3(0,-.61,.06),Vector3(.19,.12,.27),INK)
		limbs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(side*.26,1.28,0)
		body.add_child(arm)
		_resident_part(arm,"cyl",Vector3(0,-.21,0),Vector3(.14,.42,.14),clothing.darkened(.12))
		_resident_part(arm,"ball",Vector3(0,-.44,0),Vector3(.15,.17,.15),tint)
		limbs.append(arm)
	_residents.append({"person":person,"base":p,"body":body,"limbs":limbs,"phase":float(index)*1.73,"walking":index%3!=0})

func _make_residents() -> void:
	var tones := [Color("#e3b69c"),Color("#c48c71"),Color("#ebbfa7")]
	var shirts := [Color("#706e9f"),Color("#a76464"),Color("#527d83"),Color("#9a855b"),Color("#9a6c88")]
	var positions := [
		Vector3(-7.10,.09,-90),Vector3(7.12,.09,-73),Vector3(-46.0-4.8,.09,-16),Vector3(47.0+3.7,.09,31),
		Vector3(-7.1,.09,80),Vector3(7.1,.09,137),Vector3(50.9,.09,193),
		Vector3(-119.25,.09,-28),Vector3(-189.25,.09,26),Vector3(-130.7,.09,81),
		Vector3(130.75,.09,-29),Vector3(200.7,.09,-25),Vector3(189.25,.09,82),Vector3(200.75,.09,193)
	]
	for i in range(positions.size()):
		_make_resident(positions[i],i,tones[i%tones.size()],shirts[i%shirts.size()])

func _animate_residents() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for entry: Dictionary in _residents:
		var person: Node3D = entry.person
		var anchor: Vector3 = entry.base
		if cam.global_position.distance_squared_to(anchor)>4356.0:
			person.hide()
			continue
		person.show()
		var phase: float = entry.phase
		var walking: bool = entry.walking
		var t := _clock_time*.48+phase
		var wave := sin(t)
		person.position.z = anchor.z+wave*1.9 if walking else anchor.z
		person.rotation.y = (0.0 if cos(t)>=0.0 else PI) if walking else phase
		var body: Node3D = entry.body
		var speed_factor := absf(cos(t)) if walking else .08
		var swing := sin(_clock_time*4.6+phase)*.29*speed_factor
		body.position.y = absf(swing)*.12
		var limbs: Array = entry.limbs
		for i in range(limbs.size()):
			var limb: Node3D = limbs[i]
			limb.rotation.x = swing if i==0 or i==3 else -swing

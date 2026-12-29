class_name DeliveryTarget
extends Node3D
## One active mailbox trigger and lightweight world-space navigation beacon.

var area: Area3D
var beacon: Node3D
var ring: MeshInstance3D
var cone: MeshInstance3D
var caption: Label3D
var target_id: String = ""
var elapsed: float = 0.0

func _ready() -> void:
	area = Area3D.new()
	area.name = "PostalInteractionArea"
	area.collision_layer = 0
	area.collision_mask = 2
	area.monitoring = true
	area.monitorable = false
	var shape_node := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = DeliverySession.RANGE_METERS
	shape_node.shape = shape
	shape_node.position.y = 0.55
	area.add_child(shape_node)
	add_child(area)
	beacon = Node3D.new()
	add_child(beacon)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#f9d77d")
	glow.emission_enabled = true
	glow.emission = Color("#ffd690")
	glow.emission_energy_multiplier = 0.65
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var torus := TorusMesh.new()
	torus.inner_radius = 1.12
	torus.outer_radius = 1.34
	torus.rings = 36
	torus.ring_segments = 12
	ring = MeshInstance3D.new()
	ring.mesh = torus
	ring.material_override = glow
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position.y = 0.055
	beacon.add_child(ring)
	var pointer_mesh := CylinderMesh.new()
	pointer_mesh.top_radius = 0.0
	pointer_mesh.bottom_radius = 0.26
	pointer_mesh.height = 0.65
	pointer_mesh.radial_segments = 12
	cone = MeshInstance3D.new()
	cone.mesh = pointer_mesh
	cone.material_override = glow
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cone.rotation.z = PI
	cone.position.y = 2.35
	beacon.add_child(cone)
	caption = Label3D.new()
	caption.text = "ПОЧТА"
	caption.font_size = 48
	caption.outline_size = 12
	caption.pixel_size = 0.008
	caption.modulate = Color("#fff6dd")
	caption.outline_modulate = Color("#172c39")
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.no_depth_test = false
	caption.position.y = 3.03
	beacon.add_child(caption)
	clear_target()

func show_target(target: Dictionary) -> void:
	if target.is_empty():
		clear_target()
		return
	global_position = target["position"]
	target_id = str(target["id"])
	visible = true
	area.set_deferred("monitoring", true)
	elapsed = 0.0

func clear_target() -> void:
	target_id = ""
	visible = false
	if area != null:
		area.set_deferred("monitoring", false)

func contains_rider(body: Node3D) -> bool:
	return not target_id.is_empty() and area.monitoring and area.overlaps_body(body)

func _process(delta: float) -> void:
	if not visible:
		return
	elapsed += delta
	cone.position.y = 2.25 + sin(elapsed * 3.5) * 0.16
	caption.position.y = 2.95 + sin(elapsed * 3.5) * 0.16
	var pulse: float = 1.0 + 0.07 * sin(elapsed * 3.1)
	ring.scale = Vector3(pulse, 1.0, pulse)

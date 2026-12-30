class_name PostalCamera
extends Node3D
## Collision-aware third-person follow camera. Hero/front view uses the same
## 3D model, not a separate image; camera offset does not affect controls.

var subject: PostalScooter
var pivot: Node3D
var arm: SpringArm3D
var camera: Camera3D
var view_mode: String = "hero"
var manual_orbit: float = 0.0

func _ready() -> void:
	pivot = Node3D.new()
	pivot.name = "FollowPivot"
	add_child(pivot)
	arm = SpringArm3D.new()
	arm.name = "CollisionArm"
	arm.collision_mask = 1
	arm.margin = 0.16
	arm.spring_length = 4.5
	# Camera must be a direct child of SpringArm3D for frustum collision.
	pivot.add_child(arm)
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.current = true
	camera.fov = 62.0
	camera.near = 0.12
	camera.far = 350.0
	arm.add_child(camera)

func follow(value: PostalScooter) -> void:
	subject = value
	arm.add_excluded_object(subject.get_rid())
	snap()

func set_view(mode: String) -> void:
	if mode in ["hero", "portrait", "proof_portrait", "proof_body", "proof_kick", "chase", "wide", "front"]:
		view_mode = mode
		manual_orbit = 0.0

func cycle_view() -> void:
	var modes: Array[String] = ["chase", "wide", "front"]
	var index: int = modes.find(view_mode)
	set_view(modes[(index + 1) % modes.size()])

func orbit(amount: float) -> void:
	manual_orbit = clampf(manual_orbit + amount, -0.8, 0.8)

func _target_yaw() -> float:
	if view_mode in ["portrait","proof_portrait"]:
		return subject.rotation.y+0.32+manual_orbit
	if view_mode == "proof_kick":
		return subject.rotation.y - 1.36
	if view_mode == "proof_body":
		return subject.rotation.y + 0.54 + manual_orbit
	if view_mode == "hero":
		return subject.rotation.y + 0.63 + manual_orbit
	if view_mode == "front":
		return subject.rotation.y + 0.42 + manual_orbit
	return subject.rotation.y + PI + manual_orbit

func _target_pitch() -> float:
	if view_mode in ["portrait","proof_portrait"]:
		return -0.03
	if view_mode in ["proof_body","proof_kick"]:
		return -0.08
	if view_mode == "hero":
		return -0.14
	if view_mode == "front":
		return -0.30
	if view_mode == "wide":
		return -0.42
	return -0.26

func _target_length() -> float:
	if view_mode=="proof_portrait":
		return 0.73
	if view_mode=="portrait":
		return 1.15
	if view_mode in ["proof_body","proof_kick"]:
		return 2.55
	if view_mode == "hero":
		return 2.9
	if view_mode == "front":
		return 3.3
	if view_mode == "wide":
		return 6.7
	return 4.05 + clampf(subject.actual_speed / 12.0, 0.0, 1.0) * 0.70

func _target_pos() -> Vector3:
	if view_mode in ["portrait","proof_portrait"]:
		return subject.global_position + Vector3(0.0,1.46,-0.15)
	if view_mode in ["proof_body","proof_kick"]:
		return subject.global_position + Vector3(0.0,0.86,-0.08)
	var p: Vector3 = subject.global_position + Vector3(0.0, 1.30, 0.0)
	if view_mode == "hero":
		# Offset composition leaves room for left-side menu; no cropping face.
		p += subject.forward_vector() * 0.06 + Vector3(0.0,-0.35,0.0)
	return p

func _horizontal_offset() -> float:
	if view_mode == "portrait":
		return -0.38
	if view_mode == "hero":
		return -1.05
	return 0.0

func snap() -> void:
	if subject == null:
		return
	global_position = _target_pos()
	rotation.y = _target_yaw()
	pivot.rotation.x = _target_pitch()
	arm.spring_length = _target_length()
	camera.h_offset = _horizontal_offset()
	camera.fov = 38.0 if view_mode=="proof_portrait" else (44.0 if view_mode=="portrait" else (48.0 if view_mode in ["proof_body","proof_kick"] else 62.0))

func _physics_process(delta: float) -> void:
	if subject == null:
		return
	var weight: float = 1.0 - exp(-8.0 * delta)
	global_position = global_position.lerp(_target_pos(), weight)
	rotation.y = lerp_angle(rotation.y, _target_yaw(), 1.0 - exp(-5.5 * delta))
	pivot.rotation.x = lerpf(pivot.rotation.x, _target_pitch(), weight)
	arm.spring_length = lerpf(arm.spring_length, _target_length(), weight)
	var offset: float = _horizontal_offset()
	camera.fov = lerpf(camera.fov,38.0 if view_mode=="proof_portrait" else (44.0 if view_mode=="portrait" else (48.0 if view_mode in ["proof_body","proof_kick"] else 62.0)),weight)
	camera.h_offset = lerpf(camera.h_offset, offset, weight)

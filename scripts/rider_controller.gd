class_name PostalScooter
extends CharacterBody3D
## Collision-friendly arcade scooter. Visual rider/steering are independent of
## the physics body; movement uses actual collisions, not position tweening.

const MAX_FORWARD: float = 12.0
const MAX_REVERSE: float = 3.0
const ACCELERATION: float = 5.4
const BRAKE_RATE: float = 11.0
const COAST_RATE: float = 2.5
const WHEEL_RADIUS: float = 0.31
const RIDER_PATH: String = "res://assets/characters/sakura_rider.glb"
const SCOOTER_PATH: String = "res://assets/vehicles/sakura_scooter.glb"

var speed: float = 0.0
var actual_speed: float = 0.0
var steering_input: float = 0.0
var throttle_input: float = 0.0
var brake_input: bool = false
var driving: bool = false
var visual: Node3D
var scooter_model: Node3D
var rider_model: Node3D
var front_steering: Node3D
var front_wheel: Node3D
var rear_wheel: Node3D
var start_position: Vector3 = Vector3.ZERO
var start_yaw: float = 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	up_direction = Vector3.UP
	floor_snap_length = 0.18
	floor_max_angle = deg_to_rad(38.0)
	floor_constant_speed = true
	var collision := CollisionShape3D.new()
	collision.name = "ScooterCollision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.74, 1.46, 1.52)
	collision.shape = shape
	collision.position = Vector3(0.0, 0.73, 0.03)
	add_child(collision)
	visual = Node3D.new()
	visual.name = "RiderAndScooter"
	add_child(visual)
	_load_visuals()

func _load_node(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var resource: Resource = load(path)
	if resource == null or not resource is PackedScene:
		return null
	var node: Node = (resource as PackedScene).instantiate()
	if not node is Node3D:
		node.free()
		return null
	return node as Node3D

func _load_visuals() -> void:
	scooter_model = _load_node(SCOOTER_PATH)
	if scooter_model == null:
		push_error("Missing original scooter GLB: " + SCOOTER_PATH)
	else:
		visual.add_child(scooter_model)
		front_steering = scooter_model.find_child("FrontSteer", true, false) as Node3D
		front_wheel = scooter_model.find_child("WheelFrontRoll", true, false) as Node3D
		rear_wheel = scooter_model.find_child("WheelRearRoll", true, false) as Node3D
	rider_model = _load_node(RIDER_PATH)
	if rider_model == null:
		push_error("Missing original courier GLB: " + RIDER_PATH)
	else:
		rider_model.name = "SakuraRider"
		rider_model.position = Vector3(0.0, 0.94, 0.0)
		visual.add_child(rider_model)
		var animator := rider_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if animator != null and animator.has_animation("RideIdle"):
			animator.get_animation("RideIdle").loop_mode = Animation.LOOP_LINEAR
			animator.play("RideIdle")

func set_controls(steer: float, throttle: float, brake: bool) -> void:
	steering_input = clampf(steer, -1.0, 1.0)
	throttle_input = clampf(throttle, -1.0, 1.0)
	brake_input = brake

func stop_input() -> void:
	set_controls(0.0, 0.0, false)

func set_start(pos: Vector3, yaw: float) -> void:
	start_position = pos
	start_yaw = yaw

func reset_to_start() -> void:
	place_at(start_position, start_yaw)

func place_at(pos: Vector3, yaw: float) -> void:
	global_position = pos
	rotation = Vector3(0.0, yaw, 0.0)
	velocity = Vector3.ZERO
	speed = 0.0
	actual_speed = 0.0
	stop_input()
	if visual != null:
		visual.rotation = Vector3.ZERO

func forward_vector() -> Vector3:
	return Vector3(sin(rotation.y), 0.0, cos(rotation.y))

func _physics_process(delta: float) -> void:
	if not driving:
		speed = move_toward(speed, 0.0, BRAKE_RATE * delta)
	else:
		_update_drive(delta)
	if not is_on_floor():
		velocity.y -= 16.0 * delta
	elif velocity.y < 0.0:
		velocity.y = -0.35
	var heading: Vector3 = forward_vector()
	velocity.x = heading.x * speed
	velocity.z = heading.z * speed
	var collided: bool = move_and_slide()
	var real: Vector3 = get_real_velocity()
	actual_speed = Vector2(real.x, real.z).length()
	if collided and is_on_wall() and absf(speed) > 0.35:
		# Keep motion around walls responsive and avoid grinding at full speed.
		var projected: float = real.dot(heading)
		if absf(projected) < absf(speed) * 0.4:
			speed = move_toward(speed, projected, 12.0 * delta)
	_update_visual(delta)

func _update_drive(delta: float) -> void:
	if brake_input:
		speed = move_toward(speed, 0.0, BRAKE_RATE * delta)
	elif throttle_input > 0.05:
		speed = move_toward(speed, MAX_FORWARD * throttle_input, ACCELERATION * delta)
	elif throttle_input < -0.05:
		if speed > 0.25:
			speed = move_toward(speed, 0.0, BRAKE_RATE * delta)
		else:
			speed = move_toward(speed, MAX_REVERSE * throttle_input, 3.8 * delta)
	else:
		speed = move_toward(speed, 0.0, COAST_RATE * delta)
	var moving: float = absf(speed)
	# Broad turns at high speed; low speed still permits easy town navigation.
	var turn_rate: float = lerpf(1.1, 2.05, clampf(moving / 4.0, 0.0, 1.0))
	turn_rate *= lerpf(1.0, 0.62, clampf((moving - 4.0) / 8.0, 0.0, 1.0))
	if moving < 0.15:
		turn_rate = 0.52
	# Model faces +Z: its physical right is local -X. Chase camera looks
	# along that heading, so right steering uses negative yaw (not +X).
	var direction: float = -1.0 if speed < -0.1 else 1.0
	rotation.y = wrapf(rotation.y - steering_input * turn_rate * direction * delta, -PI, PI)

func _update_visual(delta: float) -> void:
	if visual == null:
		return
	var active_steer: float = steering_input if driving else 0.0
	var lean: float = active_steer * 0.17 * clampf(absf(speed) / 5.0, 0.0, 1.0)
	visual.rotation.z = lerpf(visual.rotation.z, lean, 1.0 - exp(-8.0 * delta))
	if front_steering != null:
		front_steering.rotation.y = lerpf(front_steering.rotation.y, -active_steer * 0.18, 1.0 - exp(-12.0 * delta))
	var spin: float = speed * delta / WHEEL_RADIUS
	if front_wheel != null:
		front_wheel.rotation.x = wrapf(front_wheel.rotation.x + spin, -PI, PI)
	if rear_wheel != null:
		rear_wheel.rotation.x = wrapf(rear_wheel.rotation.x + spin, -PI, PI)

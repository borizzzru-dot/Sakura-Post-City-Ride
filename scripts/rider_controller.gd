class_name PostalScooter
extends CharacterBody3D
## Collision-friendly unpowered kick scooter. Visual rider/steering are independent of
## the physics body; movement uses actual collisions, not position tweening.

const MAX_FORWARD: float = 7.5
const MAX_REVERSE: float = 1.3
const ACCELERATION: float = 9.3
const BRAKE_RATE: float = 11.0
const COAST_RATE: float = 0.72
const WHEEL_RADIUS: float = 0.13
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
var kick_phase: float = 0.22
var kick_blend: float = 0.0
var satchel_pivot: Node3D
var leg_nodes: Dictionary = {}
const HIP_Y: float = -0.025
const LEG_LENGTH: float = 0.43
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
	shape.size = Vector3(0.70, 1.75, 1.45)
	collision.shape = shape
	collision.position = Vector3(0.0, 0.875, 0.03)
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
		satchel_pivot = rider_model.find_child("SatchelPivot", true, false) as Node3D
		rider_model.position = Vector3(0.0, 0.94, -0.23)
		visual.add_child(rider_model)
		for side in ["Left", "Right"]:
			for segment in ["Thigh", "Shin", "Foot"]:
				var key: String = side + segment
				leg_nodes[key] = rider_model.find_child(key, true, false) as Node3D
		_pose_legs(0.0)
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
	kick_phase = 0.22
	kick_blend = 0.0
	if rider_model != null:
		_pose_legs(0.0)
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
		# Force occurs during actual planted kick, not an electric motor curve.
		kick_phase = fposmod(kick_phase + delta * lerpf(1.05, 1.60, clampf(speed / MAX_FORWARD, 0.0, 1.0)), 1.0)
		if kick_phase >= 0.14 and kick_phase <= 0.61:
			var effort: float = sin(PI * (kick_phase - 0.14) / 0.47)
			speed = move_toward(speed, MAX_FORWARD * throttle_input, ACCELERATION * effort * delta * throttle_input)
		else:
			speed = move_toward(speed, 0.0, COAST_RATE * delta)
	elif throttle_input < -0.05:
		if speed > 0.25:
			speed = move_toward(speed, 0.0, BRAKE_RATE * delta)
		else:
			speed = move_toward(speed, MAX_REVERSE * throttle_input, 2.0 * delta)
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
	var lean: float = active_steer * 0.11 * clampf(absf(speed) / 5.0, 0.0, 1.0)
	visual.rotation.z = lerpf(visual.rotation.z, lean, 1.0 - exp(-8.0 * delta))
	if front_steering != null:
		front_steering.rotation.y = lerpf(front_steering.rotation.y, -active_steer * 0.052, 1.0 - exp(-12.0 * delta))
	var spin: float = speed * delta / WHEEL_RADIUS
	var kicking: bool = driving and not brake_input and throttle_input > 0.05
	kick_blend = move_toward(kick_blend, 1.0 if kicking else 0.0, 5.5 * delta)
	_pose_legs(kick_blend)
	if satchel_pivot != null:
		var follow: float = sin(kick_phase * TAU) * 0.085 * kick_blend
		satchel_pivot.rotation.x = lerpf(satchel_pivot.rotation.x, follow, 1.0 - exp(-6.0 * delta))
		satchel_pivot.rotation.z = lerpf(satchel_pivot.rotation.z, active_steer * -0.075, 1.0 - exp(-5.0 * delta))
	if front_wheel != null:
		front_wheel.rotation.x = wrapf(front_wheel.rotation.x + spin, -PI, PI)
	if rear_wheel != null:
		rear_wheel.rotation.x = wrapf(rear_wheel.rotation.x + spin, -PI, PI)

# Feet are targets; a two-link solve ensures the ankles reach the deck and ground
# without stretching the model, with anatomically forward-bending knees.
func _solve_leg(side: String, hip: Vector3, ankle_target: Vector3) -> void:
	var upper: Node3D = leg_nodes.get(side + "Thigh")
	var lower: Node3D = leg_nodes.get(side + "Shin")
	var foot: Node3D = leg_nodes.get(side + "Foot")
	if upper == null or lower == null or foot == null:
		return
	var d: Vector3 = ankle_target - hip
	var length: float = clampf(d.length(), 0.08, LEG_LENGTH * 2.0 - 0.005)
	var axis: Vector3 = d.normalized()
	var bend: Vector3 = (Vector3.MODEL_FRONT - axis * axis.dot(Vector3.MODEL_FRONT)).normalized()
	if bend.length_squared() < 0.001:
		bend = Vector3.RIGHT
	var knee: Vector3 = hip + axis * length * 0.5 + bend * sqrt(maxf(0.0, LEG_LENGTH * LEG_LENGTH - length * length * 0.25))
	var ankle: Vector3 = hip + axis * length
	upper.position = hip
	upper.basis = Basis(Quaternion(Vector3.DOWN, (knee - hip).normalized()))
	lower.position = knee
	lower.basis = Basis(Quaternion(Vector3.DOWN, (ankle - knee).normalized()))
	foot.position = ankle
	foot.rotation = Vector3.ZERO

func _pose_legs(weight: float) -> void:
	# Left sole always on deck; right foot drifts out, sweeps backward,
	# then lifts and returns before the next impulse.
	# Higher standing pelvis avoids the old crouched pose. A controlled
	# 4cm drop during propulsion gives the ground-side foot real reach.
	# Hands remain within the raised grip radius through the cycle.
	var resting_on_road: bool = absf(speed) < 0.17 and weight < 0.05
	var drop: float = 0.025 if resting_on_road else 0.04 * weight
	rider_model.position.y = 0.94 - drop
	var y_offset: float = rider_model.position.y - 0.86
	# Ankle zero of the actual shoe is 0.055m above sole; target deck
	# is 0.14m, road 0.00m. Adjust for pelvis height, not the ground.
	var deck_y: float = -0.665 - y_offset
	var road_y: float = -0.802 - y_offset
	var left := Vector3(0.042, deck_y, 0.15)
	var right := Vector3(-0.043, deck_y, -0.02)
	if resting_on_road:
		right = Vector3(-0.19, road_y, 0.0)
	var kick := right
	if kick_phase < 0.14:
		kick = Vector3(-0.195, lerpf(deck_y, road_y, kick_phase / 0.14), 0.105)
	elif kick_phase < 0.61:
		kick = Vector3(-0.195, road_y, lerpf(0.105, -0.225, (kick_phase - 0.14) / 0.47))
	else:
		var u: float = (kick_phase - 0.61) / 0.39
		kick = Vector3(-0.195, road_y + sin(PI * u * 0.5) * 0.19, lerpf(-0.225, 0.105, u))
	_solve_leg("Left", Vector3(0.077, HIP_Y, 0.0), left)
	_solve_leg("Right", Vector3(-0.077, HIP_Y, 0.0), right.lerp(kick, weight))

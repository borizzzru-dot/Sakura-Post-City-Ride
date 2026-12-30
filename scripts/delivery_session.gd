class_name DeliverySession
extends RefCounted
## Testable mission rules independent of rendering and physics.
const SHIFT_SECONDS: float = 300.0
const POINTS_PER_LETTER: int = 100
const RANGE_METERS: float = 4.3
const MAX_DELIVERY_SPEED: float = 1.8

var route: Array[Dictionary] = []
var delivered: Dictionary = {}
var cursor: int = 0
var score: int = 0
var remaining: float = SHIFT_SECONDS
var active: bool = false
var time_bonus: int = 0
var timed: bool = true
var duration: float = SHIFT_SECONDS

func build_route(markers: Array[Node], spawn: Vector3, district: int = -1, max_district: int = 3, limit: int = 0, shuffle_route: bool = false) -> int:
	var pool: Array[Dictionary] = []
	var used: Dictionary = {}
	for node in markers:
		if not node is Node3D or not node.has_meta("delivery_id"):
			continue
		var marker: Node3D = node as Node3D
		var d: int = int(marker.get_meta("district",0))
		if d > max_district or (district >= 0 and d != district):
			continue
		var id: String = str(marker.get_meta("delivery_id"))
		var title: String = str(marker.get_meta("delivery_name", id))
		var p: Vector3 = marker.global_position
		if id.is_empty() or id.length() > 64 or used.has(id) or not p.is_finite():
			continue
		used[id] = true
		pool.append({"id": id, "name": title, "position": p, "district": d})
	route.clear()
	if shuffle_route:
		pool.shuffle()
		if limit > 0 and pool.size() > limit:
			pool.resize(limit)
	var from: Vector3 = spawn
	while not pool.is_empty() and (limit <= 0 or route.size() < limit):
		var closest: int = 0
		var nearest_distance: float = INF
		for i in range(pool.size()):
			var p: Vector3 = pool[i]["position"]
			var distance: float = Vector2(from.x - p.x, from.z - p.z).length_squared()
			if distance < nearest_distance or (is_equal_approx(distance, nearest_distance) and str(pool[i]["id"]) < str(pool[closest]["id"])):
				nearest_distance = distance
				closest = i
		var selected: Dictionary = pool.pop_at(closest)
		route.append(selected)
		from = selected["position"]
	return route.size()

func begin(with_timer: bool = true, seconds: float = SHIFT_SECONDS) -> bool:
	timed = with_timer
	duration = maxf(1.0,seconds)
	delivered.clear()
	cursor = 0
	score = 0
	remaining = duration
	time_bonus = 0
	active = not route.is_empty()
	return active

func current() -> Dictionary:
	if not active or cursor < 0 or cursor >= route.size():
		return {}
	return route[cursor]

func current_distance(position: Vector3) -> float:
	var target: Dictionary = current()
	if target.is_empty():
		return INF
	var p: Vector3 = target["position"]
	return Vector2(position.x - p.x, position.z - p.z).length()

func eligible(position: Vector3, actual_speed: float, inside: bool) -> bool:
	return active and inside and absf(actual_speed) <= MAX_DELIVERY_SPEED and current_distance(position) <= RANGE_METERS

func deliver(id: String, position: Vector3, actual_speed: float, inside: bool) -> bool:
	var target: Dictionary = current()
	if target.is_empty() or str(target["id"]) != id or delivered.has(id) or not eligible(position, actual_speed, inside):
		return false
	delivered[id] = true
	cursor += 1
	score += POINTS_PER_LETTER
	return true

func tick(delta: float) -> void:
	if active and timed:
		remaining = maxf(0.0, remaining - maxf(0.0, delta))

func is_complete() -> bool:
	return not route.is_empty() and cursor >= route.size()

func finish() -> int:
	if not active:
		return score
	active = false
	time_bonus = maxi(0, floori(remaining)) * 2 if is_complete() and timed else 0
	score += time_bonus
	return score

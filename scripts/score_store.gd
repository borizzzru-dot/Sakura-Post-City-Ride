extends Node
## Small versioned local save. Never stores account, device or network data.

const SCHEMA: int = 1
const MAX_SAVE_BYTES: int = 65536
const MAX_TOTAL: int = 2000000000
var storage_path: String = "user://sakura_post_progress.json"
var best_score: int = 0
var total_points: int = 0
var total_deliveries: int = 0
var completed_shifts: int = 0
var quality: String = "balanced"

func _ready() -> void:
	load_progress()

func _bounded_int(value: Variant, maximum: int = MAX_TOTAL) -> int:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return 0
	var number: float = float(value)
	if not is_finite(number):
		return 0
	return clampi(int(clampf(number, 0.0, float(maximum))), 0, maximum)

func _read_record(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_SAVE_BYTES:
		return {}
	var raw: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var record: Dictionary = raw
	if _bounded_int(record.get("version"), SCHEMA + 1) != SCHEMA:
		return {}
	return record

func load_progress() -> void:
	var record: Dictionary = _read_record(storage_path)
	if record.is_empty():
		record = _read_record(storage_path + ".bak")
	best_score = _bounded_int(record.get("best_score"), 1000000)
	total_points = _bounded_int(record.get("total_points"))
	total_deliveries = _bounded_int(record.get("total_deliveries"))
	completed_shifts = _bounded_int(record.get("completed_shifts"))
	var saved_quality: Variant = record.get("quality", "balanced")
	quality = str(saved_quality) if saved_quality in ["balanced", "high"] else "balanced"

func record_shift(points: int, deliveries: int, complete: bool) -> bool:
	var bounded_points: int = clampi(points, 0, 1000000)
	best_score = maxi(best_score, bounded_points)
	total_points = mini(MAX_TOTAL, total_points + bounded_points)
	total_deliveries = mini(MAX_TOTAL, total_deliveries + clampi(deliveries, 0, 1000))
	if complete:
		completed_shifts = mini(MAX_TOTAL, completed_shifts + 1)
	return save_progress()

func set_quality(next: String) -> bool:
	if next not in ["balanced", "high"]:
		return false
	quality = next
	return save_progress()

func save_progress() -> bool:
	var record := {
		"version": SCHEMA,
		"best_score": best_score,
		"total_points": total_points,
		"total_deliveries": total_deliveries,
		"completed_shifts": completed_shifts,
		"quality": quality
	}
	var temp: String = storage_path + ".tmp"
	var backup: String = storage_path + ".bak"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(record))
	file.flush()
	var write_ok: bool = file.get_error() == OK
	file.close()
	if not write_ok or _read_record(temp).is_empty():
		return false
	# Preserve the last valid file if replacement fails. Invalid existing data
	# is never used as a backup. Every filename is inside the app's own user://.
	var has_current: bool = FileAccess.file_exists(storage_path)
	if has_current and not _read_record(storage_path).is_empty():
		if FileAccess.file_exists(backup):
			if DirAccess.remove_absolute(backup) != OK:
				return false
		if DirAccess.rename_absolute(storage_path, backup) != OK:
			return false
	elif has_current:
		if DirAccess.remove_absolute(storage_path) != OK:
			return false
	if DirAccess.rename_absolute(temp, storage_path) != OK:
		if FileAccess.file_exists(backup) and not FileAccess.file_exists(storage_path):
			DirAccess.rename_absolute(backup, storage_path)
		return false
	return true

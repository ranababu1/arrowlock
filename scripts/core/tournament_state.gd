class_name TournamentState
extends RefCounted
## Local progress of the three tournaments. Separate from Progress: nothing
## here touches Normal mode, and nothing in Normal mode counts here.
##
## Per kind: the period being played, the best points of each tournament
## level in that period, and the highest total Play Games has confirmed. When
## the period changes, all of it is dropped (also any unsent result).

const VERSION := 1

## kind -> {"period_id": String, "best": {index(int) -> points(int)}, "sent": int}
var _kinds: Dictionary = {}
var path: String


func _init(p_path: String = "") -> void:
	path = p_path
	for kind in TournamentSchedule.KINDS:
		_kinds[kind] = {"period_id": "", "best": {}, "sent": 0}


## Points to the period the server says is current. Returns true when that was
## a different period, so local progress and any unsent result were dropped.
func sync_period(kind: String, period_id: String) -> bool:
	var entry: Dictionary = _kinds[kind]
	if entry["period_id"] == period_id:
		return false
	entry["period_id"] = period_id
	entry["best"] = {}
	entry["sent"] = 0
	save()
	return true


func period_id(kind: String) -> String:
	return _kinds[kind]["period_id"]


## Records a cleared level (index 1-based). Ignored when `period_id` is not the
## period in `kind` (the round ended while the player was playing).
## Returns true when the best for that level changed.
func record(kind: String, period_id_now: String, index: int, points: int) -> bool:
	var entry: Dictionary = _kinds[kind]
	if entry["period_id"] != period_id_now or index < 1 or points < 0:
		return false
	var best: Dictionary = entry["best"]
	if best.has(index) and best[index] >= points:
		return false
	best[index] = points
	save()
	return true


func best_points(kind: String, index: int) -> int:
	return int(_kinds[kind]["best"].get(index, 0))


func is_cleared(kind: String, index: int) -> bool:
	return _kinds[kind]["best"].has(index)


## Levels are played in order: 1 is open, n+1 opens after n is cleared.
func is_unlocked(kind: String, index: int) -> bool:
	return index == 1 or (index > 1 and is_cleared(kind, index - 1))


## First level not cleared yet (1 when none is).
func next_index(kind: String) -> int:
	var i := 1
	while is_cleared(kind, i):
		i += 1
	return i


## Period score: sum of the best points of every level.
func total(kind: String) -> int:
	var sum := 0
	for points in _kinds[kind]["best"].values():
		sum += int(points)
	return sum


## The total to send, or -1 when Play Games already has it.
func score_to_submit(kind: String) -> int:
	var t := total(kind)
	return t if t > int(_kinds[kind]["sent"]) else -1


## Play Games confirmed `score` for `period_id`. A confirmation for another
## period is ignored (the period ended while the submit was in flight).
func mark_sent(kind: String, period_id_sent: String, score: int) -> void:
	var entry: Dictionary = _kinds[kind]
	if entry["period_id"] != period_id_sent:
		return
	entry["sent"] = maxi(int(entry["sent"]), score)
	save()


func to_dict() -> Dictionary:
	var out := {"version": VERSION}
	for kind in TournamentSchedule.KINDS:
		var entry: Dictionary = _kinds[kind]
		var best := {}
		for index in entry["best"]:
			best[str(index)] = entry["best"][index]
		out[kind] = {"period_id": entry["period_id"], "best": best, "sent": entry["sent"]}
	return out


func load_dict(data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", -1)) != VERSION:
		return
	for kind in TournamentSchedule.KINDS:
		var raw: Variant = data.get(kind)
		if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("best")) != TYPE_DICTIONARY:
			continue
		var best := {}
		for key in raw["best"]:
			var points := int(raw["best"][key])
			if str(key).is_valid_int() and int(key) >= 1 and points >= 0:
				best[int(key)] = points
		_kinds[kind] = {"period_id": str(raw.get("period_id", "")), "best": best,
			"sent": maxi(0, int(raw.get("sent", 0)))}


func load_file() -> void:
	if path == "" or not FileAccess.file_exists(path):
		return
	load_dict(JSON.parse_string(FileAccess.get_file_as_string(path)))


## Temp file then rename, like SaveService, so a crash cannot truncate it.
func save() -> bool:
	if path == "":
		return true
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_error("Tournament save failed: cannot open %s (error %d)" % [tmp, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(to_dict()))
	file.close()
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		push_error("Tournament save failed: rename error %d" % err)
		return false
	return true

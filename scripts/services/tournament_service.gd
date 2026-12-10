class_name TournamentService
extends Node
## Tournament data for the app: asks the tournament server which periods are
## running (GET {api_base}/v1/tournaments), keeps the server-time clock, owns
## the local TournamentState and builds each period's level set.
##
## Internet is mandatory: with no successful answer there is no tournament, and
## `gate` tells the UI why. The app never does its own period math.

signal refreshed(ok: bool)

const CONFIG_PATH := "res://data/tournaments.json"
const SAVE_PATH := "user://tournament.json"
const DEFAULT_TIMEOUT := 8.0
const DEFAULT_REFRESH := 600.0

const GATE_OK := "ok"
const GATE_OFFLINE := "offline"  ## never reached the server
const GATE_RECONNECT := "reconnect"  ## data is stale or a period ended

var schedule := TournamentSchedule.new()
var state := TournamentState.new()
## True while the last fetch worked.
var online := false
var api_base := ""
var timeout := DEFAULT_TIMEOUT
var refresh_seconds := DEFAULT_REFRESH
## Device clock in unix seconds; tests replace it.
var clock: Callable = func() -> float: return Time.get_unix_time_from_system()

var _pack_dir := ""
var _tier := Difficulty.DIFFICULT
var _source: Array[Dictionary] = []
var _http: HTTPRequest
var _fetching := false
## kind -> {"period_id": String, "levels": Array[Dictionary]}
var _level_cache: Dictionary = {}


## `config_path`/`save_path` are for tests.
func start(config_path: String = CONFIG_PATH, save_path: String = SAVE_PATH) -> void:
	_load_config(config_path)
	state = TournamentState.new(save_path)
	state.load_file()
	_http = HTTPRequest.new()
	_http.timeout = timeout
	add_child(_http)
	_http.request_completed.connect(_on_request_completed)


## Starts a fetch (no-op while one is running). Result arrives as `refreshed`.
func fetch() -> void:
	if _fetching or _http == null or api_base == "":
		return
	var err := _http.request(api_base.trim_suffix("/") + "/v1/tournaments")
	if err != OK:
		_finish(false)
		return
	_fetching = true


func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_fetching = false
	handle_response(result == HTTPRequest.RESULT_SUCCESS, code, body.get_string_from_utf8())


## Applies one answer. Anything but a 200 with a valid body is "no connection".
## Returns true when it was accepted.
func handle_response(transport_ok: bool, code: int, body: String) -> bool:
	var parsed := {} if (not transport_ok or code != 200) else TournamentSchedule.parse(body)
	if parsed.is_empty():
		_finish(false)
		return false
	schedule.apply(parsed, float(clock.call()))
	for kind in TournamentSchedule.KINDS:
		state.sync_period(kind, schedule.periods[kind]["period_id"])
	_finish(true)
	return true


func _finish(ok: bool) -> void:
	online = ok
	refreshed.emit(ok)


## Why a level cannot start: GATE_OK, GATE_OFFLINE (no answer yet) or
## GATE_RECONNECT (stale data, ended period or failed re-fetch).
func gate() -> String:
	if not schedule.is_loaded():
		return GATE_OFFLINE
	if schedule.needs_refresh(float(clock.call()), refresh_seconds) or not online:
		return GATE_RECONNECT
	return GATE_OK


## True while `period_id` is the running period of `kind` by server time. A
## result is only recorded or sent while this holds.
func period_active(kind: String, period_id: String) -> bool:
	return schedule.periods.has(kind) and schedule.periods[kind]["period_id"] == period_id \
		and schedule.is_running(kind, float(clock.call()))


## True while `period_id` is the running period of `kind` AND it is not in its
## winners' hour. Rounds are recorded and totals submitted only while this holds.
func accepting(kind: String, period_id_now: String) -> bool:
	return period_active(kind, period_id_now) and schedule.is_open(kind, float(clock.call()))


## "open", "results" or "ended" for `kind` by server time.
func phase(kind: String) -> String:
	return schedule.phase(kind, float(clock.call()))


func period_id(kind: String) -> String:
	return schedule.periods[kind]["period_id"] if schedule.periods.has(kind) else ""


func time_left(kind: String) -> float:
	return schedule.time_left(kind, float(clock.call()))


## The 200 levels of the running period of `kind` ([] before the first fetch).
func levels(kind: String) -> Array[Dictionary]:
	if not schedule.periods.has(kind) or _source.is_empty():
		return []
	var id: String = schedule.periods[kind]["period_id"]
	var cached: Dictionary = _level_cache.get(kind, {})
	if cached.get("period_id", "") != id:
		cached = {"period_id": id, "levels": TournamentLevels.build(_source, schedule.periods[kind]["seed"], _tier)}
		_level_cache[kind] = cached
	return cached["levels"]


## Tests give a ready source list instead of loading the pack.
func set_source(source: Array[Dictionary], tier: int = Difficulty.DIFFICULT) -> void:
	_source = source
	_tier = tier
	_level_cache.clear()


func _load_config(path: String) -> void:
	if not FileAccess.file_exists(path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("%s is not a JSON object" % path)
		return
	api_base = str(data.get("api_base", "")).strip_edges()
	timeout = float(data.get("timeout_seconds", DEFAULT_TIMEOUT))
	refresh_seconds = float(data.get("refresh_seconds", DEFAULT_REFRESH))
	_tier = Difficulty.EASY if str(data.get("tier", "difficult")) == "easy" else Difficulty.DIFFICULT
	_pack_dir = str(data.get("pack_dir", ""))
	if _pack_dir != "":
		var repo := PuzzleRepository.new()
		if repo.load_dir(_pack_dir, 0):
			_source = repo.levels
		else:
			push_error("Tournament pack failed to load: %s" % "; ".join(repo.errors))

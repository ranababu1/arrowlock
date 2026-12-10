class_name TournamentSchedule
extends RefCounted
## The server's answer to GET /v1/tournaments, parsed and checked, plus the
## clock that follows server time. The app never computes period boundaries
## itself and never trusts the device clock for them: it keeps the offset
## between server time and the device clock from the last fetch.

const KINDS: Array[String] = ["daily", "weekly", "monthly"]
const KIND_TITLES: Dictionary = {"daily": "Daily", "weekly": "Weekly", "monthly": "Monthly"}
const PHASE_OPEN := "open"
const PHASE_RESULTS := "results"
const PHASE_ENDED := "ended"  ## past ends_at: waiting for the next period

## Parsed periods: kind -> {"period_id", "starts_at", "closes_at", "ends_at"
## (unix seconds), "phase" ("open" or "results" as the server said at fetch),
## "seed", "leaderboard_id" ("" when null)}. The last hour of a period
## (closes_at to ends_at) is the winners' hour: no new rounds, no submits.
var periods: Dictionary = {}
## Server time minus device time (seconds) at the moment of the fetch.
var offset := 0.0
## Device clock reading of that fetch, for the "re-fetch every 10 minutes" rule.
var fetched_at := -1.0


## Parses `text`. Returns {} for anything that is not exactly the contract:
## non-JSON, a missing field, a bad timestamp, a bad seed, ends before start.
## On success {"server_time": unix, "tournaments": {kind: period}}.
static func parse(text: String) -> Dictionary:
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var server_time := parse_time(data.get("server_time"))
	var raw: Variant = data.get("tournaments")
	if server_time < 0 or typeof(raw) != TYPE_DICTIONARY:
		return {}
	var out := {}
	for kind in KINDS:
		var entry: Variant = raw.get(kind)
		if typeof(entry) != TYPE_DICTIONARY:
			return {}
		var period_id: Variant = entry.get("period_id")
		var seed_hex: Variant = entry.get("seed")
		var starts := parse_time(entry.get("starts_at"))
		var ends := parse_time(entry.get("ends_at"))
		var closes := parse_time(entry.get("closes_at"))
		var phase: Variant = entry.get("phase")
		var board: Variant = entry.get("leaderboard_id")
		if typeof(period_id) != TYPE_STRING or period_id == "" or typeof(seed_hex) != TYPE_STRING \
				or not SeededRng.is_valid_seed(seed_hex) or starts < 0 or ends <= starts \
				or closes <= starts or closes > ends or typeof(phase) != TYPE_STRING \
				or not (phase == PHASE_OPEN or phase == PHASE_RESULTS) \
				or not (board == null or typeof(board) == TYPE_STRING):
			return {}
		out[kind] = {"period_id": period_id, "starts_at": starts, "closes_at": closes, "ends_at": ends, "phase": phase,
			"seed": seed_hex, "leaderboard_id": "" if board == null else str(board).strip_edges()}
	return {"server_time": server_time, "tournaments": out}


## ISO 8601 UTC ("2026-12-10T08:15:00Z") to unix seconds, -1 when malformed.
static func parse_time(value: Variant) -> int:
	if typeof(value) != TYPE_STRING:
		return -1
	var re := RegEx.new()
	re.compile("^\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2}Z$")
	if re.search(value) == null:
		return -1
	return int(Time.get_unix_time_from_datetime_string(String(value).trim_suffix("Z")))


## Takes a parsed response. `device_now` is the device clock at receipt.
## Returns the kinds whose period_id changed (all kinds on the first load).
func apply(parsed: Dictionary, device_now: float) -> Array[String]:
	var changed: Array[String] = []
	for kind in KINDS:
		var next: Dictionary = parsed["tournaments"][kind]
		if not periods.has(kind) or periods[kind]["period_id"] != next["period_id"]:
			changed.append(kind)
		periods[kind] = next
	offset = float(parsed["server_time"]) - device_now
	fetched_at = device_now
	return changed


func is_loaded() -> bool:
	return not periods.is_empty()


## Server time, from the device clock and the stored offset.
func now(device_now: float) -> float:
	return device_now + offset


## Seconds until this period ends (never negative).
func time_left(kind: String, device_now: float) -> float:
	if not periods.has(kind):
		return 0.0
	return maxf(0.0, float(periods[kind]["ends_at"]) - now(device_now))


## "open", "results" (winners' hour) or "ended", by server time. The server's
## own phase at the last fetch also counts, so a "results" answer is never
## played on by a slightly slow clock.
func phase(kind: String, device_now: float) -> String:
	if not periods.has(kind):
		return PHASE_ENDED
	var n := now(device_now)
	if n >= float(periods[kind]["ends_at"]):
		return PHASE_ENDED
	if n >= float(periods[kind]["closes_at"]) or periods[kind]["phase"] == PHASE_RESULTS:
		return PHASE_RESULTS
	return PHASE_OPEN


## True while new rounds and submits are allowed for `kind`.
func is_open(kind: String, device_now: float) -> bool:
	return phase(kind, device_now) == PHASE_OPEN


## True while the period known for `kind` is still running by server time.
func is_running(kind: String, device_now: float) -> bool:
	return periods.has(kind) and now(device_now) < float(periods[kind]["ends_at"])


## True when the data is old (over `max_age` seconds) or a period has ended,
## so the next level must wait for a fresh fetch.
func needs_refresh(device_now: float, max_age: float) -> bool:
	if not is_loaded() or device_now - fetched_at >= max_age or device_now < fetched_at:
		return true
	for kind in KINDS:
		if not is_running(kind, device_now):
			return true
	return false


## "5h 12m", "2d 4h", "8m 30s" for a countdown.
static func format_left(seconds: float) -> String:
	var s := int(seconds)
	var d := s / 86400
	var h := (s % 86400) / 3600
	var m := (s % 3600) / 60
	if d > 0:
		return "%dd %dh" % [d, h]
	if h > 0:
		return "%dh %dm" % [h, m]
	return "%dm %ds" % [m, s % 60]

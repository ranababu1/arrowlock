class_name TournamentSession
extends RefCounted
## One tournament as the game screen plays it: which tournament (`kind`), which
## period, its level list, and the rules for recording a clear. Scoring is the
## normal one (Economy: 100 per star plus the speed bonus, cut by wrong moves). Nothing here
## touches Progress, so coins, badges and Normal mode stay untouched.

var service: TournamentService
var kind: String
## The period this round of play belongs to. A clear is only recorded while the
## server says that period is still running.
var period_id: String
var levels: Array[Dictionary]


func _init(p_service: TournamentService, p_kind: String) -> void:
	service = p_service
	kind = p_kind
	period_id = service.period_id(kind)
	levels = service.levels(kind)


## True while this session's period is running and open (not the winners' hour).
func is_current() -> bool:
	return service.accepting(kind, period_id)


## Records a clear of level `index` (1-based) and returns
## {"ended": bool, "stars", "points", "best_points", "new_best", "total"}.
## "ended" is true when the period is over or in its winners' hour ("closed"
## is true then): nothing is recorded (or sent).
func record(index: int, arrow_count: int, moves_limit: int, moves_used: int, wasted_taps: int, seconds: float, wrong_moves: int = -1) -> Dictionary:
	if not is_current():
		# "closed": the period still runs but its winners' hour has begun.
		return {"ended": true, "closed": service.period_active(kind, period_id)}
	if arrow_count < 1 or moves_limit < arrow_count or moves_used < arrow_count \
			or wasted_taps < 0 or wasted_taps > moves_used:
		push_error("tournament record: inconsistent result for level %d" % index)
		return {"ended": false, "stars": 0, "points": 0, "best_points": 0, "new_best": false,
			"total": service.state.total(kind)}
	var stars := Economy.stars_for(wasted_taps, moves_limit - arrow_count)
	var wrong := wasted_taps if wrong_moves < 0 else wrong_moves
	var points := Economy.level_points(stars, seconds, arrow_count, wrong)
	var new_best := service.state.record(kind, period_id, index, points)
	return {"ended": false, "stars": stars, "points": points,
		"best_points": service.state.best_points(kind, index), "new_best": new_best,
		"total": service.state.total(kind)}


## The next level to open after `index`, or -1 (last level, or still locked).
func next_index(index: int) -> int:
	if index < levels.size() and service.state.is_unlocked(kind, index + 1):
		return index + 1
	return -1

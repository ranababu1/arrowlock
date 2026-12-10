class_name Economy
extends RefCounted
## Tuning constants for rewards. Kept in one place so balancing never touches
## gameplay code. Not yet tested against real players.
##
## Balance rule (checked by the tests): a player who scrapes through every
## level with one star earns about one Hint per level (20 + 5 = 25 per level,
## plus 50 per finished world, against a 30-coin Hint), so a struggling player
## is never locked out of help. A perfect player earns roughly twice that.

const START_COINS := 100
const CLEAR_BASE_COINS := 20
const COINS_PER_STAR := 5
const WORLD_COMPLETE_BONUS := 50

## Difficult levels pay this many times the Easy reward.
const HARD_REWARD_MULTIPLIER := 2

const PRICE_UNDO := 20
const PRICE_HINT := 30
const PRICE_EXTRA_MOVES := 50
const EXTRA_MOVES := 3

const LEVELS_PER_WORLD := 10
## Levels open from the start in each mode; every later level opens when the
## one before it is cleared (owner decision 2026-11-23).
const OPEN_LEVELS := 3

const MAX_STARS := 3

## Score (the leaderboard number). A level's score is its stars plus a speed
## bonus, cut down by wrong moves; each level keeps its best score and the
## leaderboard posts the sum.
const POINTS_PER_STAR := 100
## The speed bonus approaches this for an instant solve and never reaches it.
const SPEED_BONUS_MAX := 200
## Par time per arrow, in seconds. Solving in exactly par time earns half of
## SPEED_BONUS_MAX; twice as fast earns two thirds, and so on.
const PAR_SECONDS_PER_ARROW := 3.0
## Highest possible score of one level (3 stars and a perfect speed bonus).
const MAX_LEVEL_POINTS := POINTS_PER_STAR * MAX_STARS + SPEED_BONUS_MAX
## Wrong moves (every wasted tap of the attempt, undo does not erase them) cut
## the star points: 0 and 1 keep all of them, 2 keep 80%, 3 keep 50%, 4 or more
## score nothing. Only a clean (0 wrong) clear earns the speed bonus.
const WRONG_MOVES_NO_BONUS := 1
const WRONG_MOVES_2_FACTOR := 0.8
const WRONG_MOVES_3_FACTOR := 0.5
const WRONG_MOVES_ZERO := 4
## Upper limit of both Play Console score leaderboards (set to 0..1,000,000).
const LEADERBOARD_MAX := 1_000_000


## 3 stars: no wasted taps. 2 stars: wasted taps used at most half the slack
## (slack = moves_limit - arrow_count). 1 star: cleared.
static func stars_for(wasted_taps: int, slack: int) -> int:
	if wasted_taps <= 0:
		return 3
	if wasted_taps * 2 <= slack:
		return 2
	return 1


## Speed bonus for clearing `arrow_count` arrows in `seconds`. It falls
## smoothly with time and never hits zero, so faster always scores more and two
## players rarely tie. Unknown time (negative) earns no bonus.
static func speed_bonus(seconds: float, arrow_count: int) -> int:
	if seconds < 0.0 or arrow_count < 1:
		return 0
	var par := PAR_SECONDS_PER_ARROW * arrow_count
	return roundi(SPEED_BONUS_MAX * par / (par + seconds))


## Share of the star points kept after `wrong_moves` wrong moves.
static func wrong_move_factor(wrong_moves: int) -> float:
	if wrong_moves >= WRONG_MOVES_ZERO:
		return 0.0
	if wrong_moves == 3:
		return WRONG_MOVES_3_FACTOR
	if wrong_moves == 2:
		return WRONG_MOVES_2_FACTOR
	return 1.0


## Score of one clear. 0 wrong moves: stars plus the speed bonus. 1 wrong: the
## star points only. 2 wrong: 80% of them. 3 wrong: 50%. 4 or more: nothing.
## Whole points. Stars and coins are not affected by this.
static func level_points(stars: int, seconds: float, arrow_count: int, wrong_moves: int = 0) -> int:
	var base := POINTS_PER_STAR * stars
	if wrong_moves <= 0:
		return base + speed_bonus(seconds, arrow_count)
	return roundi(base * wrong_move_factor(wrong_moves))


## One line for the results screen explaining the score ("" when there is
## nothing special to say). `bonus` is the speed bonus that was paid.
static func score_note(wrong_moves: int, bonus: int) -> String:
	if wrong_moves <= 0:
		return "Speed bonus +%d" % bonus if bonus > 0 else ""
	var moves := "%d wrong move%s" % [wrong_moves, "" if wrong_moves == 1 else "s"]
	if wrong_moves >= WRONG_MOVES_ZERO:
		return "%s: 0 points" % moves
	if wrong_moves == 1:
		return "%s: no speed bonus" % moves
	return "%s: -%d%%" % [moves, roundi((1.0 - wrong_move_factor(wrong_moves)) * 100.0)]

class_name TournamentLevels
extends RefCounted
## Builds the level set of one tournament period from its seed. The same seed
## gives the same levels on every device: a seeded shuffle of the pack, a
## board transform per level, and a seeded colour order for colour levels.

## Levels with turners turn clockwise, so a mirror (t 4..7) would change the
## puzzle. They only get rotations.
const ROTATIONS := 4


## `source` is the pack's level list (PuzzleRepository.levels). `tier` is the
## Difficulty of that pack (it decides countdown and flip timings, which stay
## those of the source level). Returns levels shaped like the pack's, with
## ids 1..n (the tournament index) plus:
## "source_id", "transform", "countdown", "flip_period", "color_order".
static func build(source: Array[Dictionary], seed_hex: String, tier: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if source.is_empty() or not SeededRng.is_valid_seed(seed_hex):
		return out
	var rng := SeededRng.from_seed(seed_hex)
	var order: Array = range(source.size())
	rng.shuffle(order)
	for i in order.size():
		var src: Dictionary = source[order[i]]
		var board: BoardState = src["board"]
		var t := rng.below(ROTATIONS if board.has_turners() else BoardCanon.TRANSFORM_COUNT)
		var colors := int(src.get("colors", 0))
		var color_order: Array[int] = []
		if colors > 0:
			var pool: Array = range(GameController.COLOR_CHOICES)
			rng.shuffle(pool)
			for c in pool.slice(0, colors):
				color_order.append(c)
		var src_id: int = src["id"]
		out.append({
			"id": i + 1,
			"source_id": src_id,
			"name": src["name"],
			"board": BoardCanon.transform(board, t),
			"moves_limit": src["moves_limit"],
			"colors": colors,
			"variant_of": -1,
			"transform": t,
			"countdown": Difficulty.HARD_COUNTDOWN if tier == Difficulty.DIFFICULT else 0.0,
			"flip_period": Difficulty.HARD_FLIP_PERIOD if tier == Difficulty.DIFFICULT else Difficulty.EASY_FLIP_PERIOD,
			"color_order": color_order,
		})
	return out


## A stable text form of a built set, for byte-for-byte comparisons in tests.
static func fingerprint(levels: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	for level in levels:
		parts.append("%d|%d|%d|%s|%s" % [level["id"], level["source_id"], level["transform"],
			BoardCanon.layout_key(level["board"]), ",".join(level["color_order"].map(func(c: int) -> String: return str(c)))])
	return "\n".join(parts)

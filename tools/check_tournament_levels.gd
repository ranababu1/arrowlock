extends SceneTree
## Checks that every level of both packs stays solvable under every transform a
## tournament can give it (turners: rotations 0..3; others: all 8), within the
## level's moves_limit. Slow on purpose: it is the full version of the sample
## in tests/run_tests.gd.
## Run: godot --headless --path . -s tools/check_tournament_levels.gd
## Exit code is non-zero when any level fails.

const PACKS: Array[String] = ["res://data/packs", "res://data/packs_hard"]


func _initialize() -> void:
	var checked := 0
	var failed := 0
	for dir in PACKS:
		var repo := PuzzleRepository.new()
		if not repo.load_dir(dir, 0):
			printerr("cannot load %s: %s" % [dir, "; ".join(repo.errors)])
			quit(1)
			return
		for level in repo.levels:
			var board: BoardState = level["board"]
			var count := TournamentLevels.ROTATIONS if board.has_turners() else BoardCanon.TRANSFORM_COUNT
			for t in count:
				checked += 1
				var result := PuzzleSolver.solve_search(BoardCanon.transform(board, t))
				var ok: bool = result["status"] == PuzzleSolver.SOLVED and result["order"].size() <= level["moves_limit"]
				if not ok:
					failed += 1
					printerr("FAIL: %s level %d transform %d (%s)" % [dir, level["id"], t, result["status"]])
	print("Checked %d level/transform pairs: %d failed" % [checked, failed])
	quit(1 if failed > 0 else 0)

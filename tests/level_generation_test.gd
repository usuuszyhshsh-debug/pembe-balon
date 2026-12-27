extends SceneTree

const GAME_SCRIPT = preload("res://scripts/game.gd")


func _initialize() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var game = GAME_SCRIPT.new()
	root.add_child(game)
	var previous_extra_rocks := 0

	for level in range(1, 121):
		game.current_level = level
		game._build_level()

		var expected_extra_rocks: int = game._extra_rock_count_for_level(level)
		var actual_extra_rocks: int = game.rock_positions.size() - game.candy_positions.size()
		if game.candy_positions.size() != game.LEVEL_CANDY_COUNT:
			_fail("Level %d has an incorrect candy count." % level)
			return
		if actual_extra_rocks != expected_extra_rocks:
			_fail("Level %d has %d extra rocks; expected %d." % [level, actual_extra_rocks, expected_extra_rocks])
			return
		if expected_extra_rocks < previous_extra_rocks:
			_fail("Rock difficulty went down at level %d." % level)
			return
		if expected_extra_rocks > game.LEVEL_MAX_EXTRA_ROCK_COUNT:
			_fail("Rock difficulty exceeded its cap at level %d." % level)
			return
		if not game._all_targets_reachable_without_pushing(game.player_pos):
			_fail("A candy or the exit is unreachable at level %d." % level)
			return

		for candy_position in game.candy_positions:
			if not game.rock_positions.has(candy_position + Vector2i.UP):
				_fail("A candy is missing its overhead rock at level %d." % level)
				return
		for path_position in game.safe_path:
			if game.rock_positions.has(path_position):
				_fail("A rock blocks the guaranteed route at level %d." % level)
				return

		previous_extra_rocks = expected_extra_rocks

	print("PASS: 120 levels have gradually increasing, capped rock counts and reachable targets.")
	game.queue_free()
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)

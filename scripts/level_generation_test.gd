extends SceneTree

const GAME_SCRIPT = preload("res://scripts/game.gd")
const LEVELS_TO_TEST := 300


func _initialize() -> void:
	call_deferred("_run_level_tests")


func _run_level_tests() -> void:
	for level in range(1, LEVELS_TO_TEST + 1):
		var game := Node2D.new()
		game.set_script(GAME_SCRIPT)
		game.set("current_level", level)
		root.add_child(game)

		var grid: Array = game.get("grid")
		var player: Vector2i = game.get("player_pos")
		var exit_position: Vector2i = game.get("exit_pos")
		var candies: Array = game.get("candy_positions")
		var rocks: Array = game.get("rock_positions")
		var path: Array = game.get("safe_path")
		var candy_total: int = int(game.get("candy_total"))
		var expected_candies := mini(6 + int(floor(float(level - 1) / 2.0)), 12)
		var expected_extra_rocks := mini(16 + level * 2, 36)

		if candy_total != expected_candies:
			_fail(game, "Level %d difficulty scaling expected %d candies, got %d." % [level, expected_candies, candy_total])
			return

		if rocks.size() < candy_total + expected_extra_rocks:
			_fail(game, "Level %d is missing its increased rock count." % level)
			return

		if candies.size() != candy_total:
			_fail(game, "Level %d has %d candies; expected %d." % [level, candies.size(), candy_total])
			return

		if not path.has(player) or not path.has(exit_position):
			_fail(game, "Level %d has a broken guaranteed path." % level)
			return

		for y in range(1, 9):
			for x in range(1, 19):
				if grid[y][x] != "d":
					_fail(game, "Level %d has a pre-dug or empty soil cell at %d,%d." % [level, x, y])
					return

		for candy_value in candies:
			var candy: Vector2i = candy_value
			if not rocks.has(candy + Vector2i.UP):
				_fail(game, "Level %d candy at %s has no rock above it." % [level, str(candy)])
				return
			if rocks.has(candy):
				_fail(game, "Level %d candy overlaps a rock at %s." % [level, str(candy)])
				return
			if not bool(game.call("_is_reachable_without_pushing", player, candy)):
				_fail(game, "Level %d candy at %s is unreachable." % [level, str(candy)])
				return

		if not bool(game.call("_is_reachable_without_pushing", player, exit_position)):
			_fail(game, "Level %d exit is unreachable." % level)
			return

		for rock_value in rocks:
			var rock: Vector2i = rock_value
			if path.has(rock):
				_fail(game, "Level %d places a rock on the guaranteed path." % level)
				return

		root.remove_child(game)
		game.free()

	# Verify that a rock cannot break through un-dug soil, and that it moves
	# only after both horizontal sides are clear.
	var physics_game := Node2D.new()
	physics_game.set_script(GAME_SCRIPT)
	root.add_child(physics_game)
	var physics_grid: Array = physics_game.get("grid")
	for y in range(10):
		for x in range(20):
			physics_grid[y][x] = "#"
	for x in range(1, 19):
		physics_grid[5][x] = "."
	physics_grid[5][4] = "d"
	physics_grid[5][5] = "d"
	physics_grid[5][6] = "d"
	physics_game.set("player_pos", Vector2i(4, 5))
	physics_game.set("exit_pos", Vector2i(18, 8))
	var physics_rocks: Array[Vector2i] = [Vector2i(5, 5)]
	var physics_candies: Array[Vector2i] = []
	physics_game.set("rock_positions", physics_rocks)
	physics_game.set("candy_positions", physics_candies)
	physics_game.call("_try_move", Vector2i.RIGHT)
	if not physics_rocks.has(Vector2i(5, 5)) or physics_game.get("player_pos") != Vector2i(4, 5):
		_fail(physics_game, "A rock moved despite soil still blocking one side.")
		return
	physics_grid[5][6] = "."
	physics_game.call("_try_move", Vector2i.RIGHT)
	if not physics_rocks.has(Vector2i(6, 5)) or physics_game.get("player_pos") != Vector2i(5, 5):
		_fail(physics_game, "A rock did not move after both sides were cleared.")
		return
	root.remove_child(physics_game)
	physics_game.free()

	print("PASS: %d levels checked. Difficulty scaling, rock density, candy access and two-side rock pushing verified." % LEVELS_TO_TEST)
	quit(0)


func _fail(game: Node2D, message: String) -> void:
	push_error(message)
	root.remove_child(game)
	game.free()
	quit(1)

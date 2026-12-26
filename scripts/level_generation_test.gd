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

	print("PASS: %d cave levels checked. All soil-filled, all candies reachable and covered, every exit reachable." % LEVELS_TO_TEST)
	quit(0)


func _fail(game: Node2D, message: String) -> void:
	push_error(message)
	root.remove_child(game)
	game.free()
	quit(1)

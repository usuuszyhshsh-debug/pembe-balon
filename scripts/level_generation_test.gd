extends SceneTree

const GAME_SCRIPT = preload("res://scripts/game.gd")
const LEVELS_TO_TEST := 50


func _initialize() -> void:
	call_deferred("_run_level_tests")


func _run_level_tests() -> void:
	for level in range(1, LEVELS_TO_TEST + 1):
		if level % 10 == 0:
			print("Checked %d / %d levels..." % [level, LEVELS_TO_TEST])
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
		var candy_total := int(game.get("candy_total"))
		var expected_candies := 15

		if candy_total != expected_candies or candies.size() != expected_candies:
			_fail(game, "Level %d has %d candies; expected exactly %d." % [level, candies.size(), expected_candies])
			return

		var expected_rock_count := expected_candies + 28
		if rocks.size() != expected_rock_count:
			_fail(game, "Level %d has %d rocks; expected exactly %d." % [level, rocks.size(), expected_rock_count])
			return

		var gravity_interval := float(game.call("_rock_gravity_interval"))
		var warning_duration := float(game.call("_rock_warning_duration"))
		if absf(gravity_interval - 0.16) > 0.0001:
			_fail(game, "Level %d has an incorrect rock-fall interval: %f." % [level, gravity_interval])
			return
		if absf(warning_duration - 0.5) > 0.0001:
			_fail(game, "Level %d has a changing rock warning duration: %f." % [level, warning_duration])
			return

		if not path.has(player) or not path.has(exit_position):
			_fail(game, "Level %d has a broken guaranteed route." % level)
			return

		if grid[player.y][player.x] != ".":
			_fail(game, "Level %d spawn tile was not cleared for the balloon." % level)
			return

		for y in range(1, 9):
			for x in range(1, 19):
				if Vector2i(x, y) == player:
					continue
				if grid[y][x] != "d":
					_fail(game, "Level %d has an unintended pre-dug cell at %d,%d." % [level, x, y])
					return

		for candy_value in candies:
			var candy: Vector2i = candy_value
			if not rocks.has(candy + Vector2i.UP):
				_fail(game, "Level %d candy at %s has no rock directly above it." % [level, str(candy)])
				return
			if rocks.has(candy):
				_fail(game, "Level %d candy overlaps a rock at %s." % [level, str(candy)])
				return

			var route_distance := 999
			for route_cell in path:
				var route_point: Vector2i = route_cell
				route_distance = mini(route_distance, abs(candy.x - route_point.x) + abs(candy.y - route_point.y))
			if route_distance < 2:
				_fail(game, "Level %d candy at %s is too close to the easy route." % [level, str(candy)])
				return

		if not bool(game.call("_all_targets_reachable_without_pushing", player)):
			_fail(game, "Level %d has an unreachable candy or exit." % level)
			return

		var seen_rocks: Dictionary = {}
		for rock_value in rocks:
			var rock: Vector2i = rock_value
			if not game.call("_inside_grid", rock) or rock.x == 0 or rock.x == 19 or rock.y == 0 or rock.y == 9:
				_fail(game, "Level %d placed a rock outside the playable cave." % level)
				return
			if seen_rocks.has(rock):
				_fail(game, "Level %d generated a duplicate rock at %s." % [level, str(rock)])
				return
			seen_rocks[rock] = true
			if path.has(rock):
				_fail(game, "Level %d placed a rock on the guaranteed route." % level)
				return

		root.remove_child(game)
		game.free()

	if not _test_rock_pushing():
		return
	if not _test_rock_falling():
		return
	if not _test_exit_and_collectibles():
		return
	if not _test_game_state_timers():
		return

	print("PASS: %d levels and gameplay rules checked (difficulty, reachability, rock pushing/falling, exit lock, restart)." % LEVELS_TO_TEST)
	quit(0)


func _test_rock_pushing() -> bool:
	var game := Node2D.new()
	game.set_script(GAME_SCRIPT)
	root.add_child(game)

	var grid: Array = game.get("grid")
	for y in range(10):
		for x in range(20):
			grid[y][x] = "#"
	for x in range(1, 19):
		grid[5][x] = "."
	grid[5][5] = "d"
	grid[5][6] = "d"
	game.set("player_pos", Vector2i(4, 5))
	game.set("exit_pos", Vector2i(18, 8))
	var rocks: Array[Vector2i] = [Vector2i(5, 5)]
	var candies: Array[Vector2i] = []
	game.set("rock_positions", rocks)
	game.set("candy_positions", candies)

	# The cell on the far side is still soil: the rock must not move.
	game.call("_try_move", Vector2i.RIGHT)
	if rocks.has(Vector2i(6, 5)) or game.get("player_pos") != Vector2i(4, 5):
		_fail(game, "A rock moved even though one side was still soil.")
		return false

	# Both side cells are now dug: pushing to the right must work.
	grid[5][6] = "."
	game.call("_try_move", Vector2i.RIGHT)
	if not rocks.has(Vector2i(6, 5)) or game.get("player_pos") != Vector2i(5, 5):
		_fail(game, "A rock did not move after both sides were dug.")
		return false

	# Repeat from the opposite direction to catch one-sided push regressions.
	game.set("player_pos", Vector2i(6, 5))
	rocks.clear()
	rocks.append(Vector2i(5, 5))
	grid[5][4] = "d"
	grid[5][5] = "d"
	grid[5][6] = "."
	game.set("move_cooldown", 0.0)
	game.call("_try_move", Vector2i.LEFT)
	if rocks.has(Vector2i(4, 5)) or game.get("player_pos") != Vector2i(6, 5):
		_fail(game, "A rock moved left while the other side was still soil.")
		return false

	grid[5][4] = "."
	game.set("move_cooldown", 0.0)
	game.call("_try_move", Vector2i.LEFT)
	if not rocks.has(Vector2i(4, 5)) or game.get("player_pos") != Vector2i(5, 5):
		_fail(game, "A rock did not move left after both sides were dug.")
		return false

	root.remove_child(game)
	game.free()
	return true


func _test_rock_falling() -> bool:
	var game := Node2D.new()
	game.set_script(GAME_SCRIPT)
	root.add_child(game)

	var grid: Array = game.get("grid")
	for y in range(10):
		for x in range(20):
			grid[y][x] = "#"
	for y in range(1, 9):
		for x in range(1, 19):
			grid[y][x] = "d"

	game.set("player_pos", Vector2i(1, 1))
	grid[1][1] = "."
	var rocks: Array[Vector2i] = [Vector2i(5, 4)]
	game.set("rock_positions", rocks)

	# Soil below the rock must stop it.
	game.call("_update_rocks")
	if not rocks.has(Vector2i(5, 4)):
		_fail(game, "A rock fell through un-dug soil.")
		return false

	# A dug cell below the rock allows it to fall exactly one tile.
	grid[5][5] = "."
	game.call("_update_rocks")
	if not rocks.has(Vector2i(5, 5)) or rocks.has(Vector2i(5, 4)):
		_fail(game, "A rock did not fall into a dug empty cell.")
		return false

	# A rock above the player must warn first, then trigger game over.
	rocks.clear()
	rocks.append(Vector2i(7, 4))
	game.set("player_pos", Vector2i(7, 5))
	grid[5][7] = "."
	game.set("game_state", "playing")
	game.call("_update_rocks")
	var warnings: Dictionary = game.get("rock_warning_timers")
	if not warnings.has(Vector2i(7, 4)) or game.get("game_state") != "playing":
		_fail(game, "A falling rock did not show its warning before impact.")
		return false
	game.call("_update_rock_warnings", float(warnings[Vector2i(7, 4)]) + 0.1)
	if game.get("game_state") != "game_over":
		_fail(game, "The rock warning timer did not trigger game over.")
		return false

	root.remove_child(game)
	game.free()
	return true


func _test_exit_and_collectibles() -> bool:
	var game := Node2D.new()
	game.set_script(GAME_SCRIPT)
	root.add_child(game)

	var grid: Array = game.get("grid")
	for y in range(10):
		for x in range(20):
			grid[y][x] = "#"
	for y in range(1, 9):
		for x in range(1, 19):
			grid[y][x] = "d"

	var player := Vector2i(2, 2)
	game.set("player_pos", player)
	grid[player.y][player.x] = "."
	game.set("exit_pos", Vector2i(3, 2))
	game.set("candy_total", 1)
	game.set("candies_collected", 0)
	var candies: Array[Vector2i] = [Vector2i(2, 3)]
	var rocks: Array[Vector2i] = []
	game.set("candy_positions", candies)
	game.set("rock_positions", rocks)

	# The exit is locked until the only candy is collected.
	game.call("_try_move", Vector2i.RIGHT)
	if game.get("player_pos") != player or game.get("game_state") != "playing":
		_fail(game, "The exit allowed the player through before collecting every candy.")
		return false

	game.set("exit_pos", Vector2i(2, 4))
	game.set("move_cooldown", 0.0)
	game.call("_try_move", Vector2i.DOWN)
	if game.get("candies_collected") != 1 or game.get("player_pos") != Vector2i(2, 3):
		_fail(game, "Entering a candy did not collect it correctly.")
		return false

	game.set("move_cooldown", 0.0)
	game.call("_try_move", Vector2i.DOWN)
	if game.get("game_state") != "level_complete":
		_fail(game, "The exit did not complete the level after all candies were collected.")
		return false

	root.remove_child(game)
	game.free()
	return true


func _test_game_state_timers() -> bool:
	var game := Node2D.new()
	game.set_script(GAME_SCRIPT)
	game.set("current_level", 7)
	root.add_child(game)

	game.call("_lose")
	game.call("_process", 3.9)
	if game.get("game_state") != "game_over":
		_fail(game, "The game-over screen disappeared before four seconds.")
		return false

	game.call("_process", 0.2)
	if game.get("game_state") != "playing" or game.get("current_level") != 7:
		_fail(game, "The current level did not restart correctly after game over.")
		return false

	game.set("game_state", "level_complete")
	game.set("transition_timer", 0.1)
	game.call("_process", 0.2)
	if game.get("current_level") != 8 or game.get("game_state") != "playing":
		_fail(game, "Completing a level did not load the next level.")
		return false

	root.remove_child(game)
	game.free()
	return true


func _fail(game: Node2D, message: String) -> void:
	push_error(message)
	if is_instance_valid(game):
		if game.get_parent() == root:
			root.remove_child(game)
		game.free()
	quit(1)

extends Node2D

const TILE_SIZE := 32
const GRID_WIDTH := 20
const GRID_HEIGHT := 10
const BOARD_TOP := 46
const BOARD_BOTTOM := BOARD_TOP + GRID_HEIGHT * TILE_SIZE
const VIEW_WIDTH := 640
const VIEW_HEIGHT := 424

# Every level uses the same high difficulty and slower rock-fall interval.
const LEVEL_CANDY_COUNT := 15
# Keep early levels lighter, then add one extra rock every four levels.
# The cap prevents difficulty from growing without limit.
const LEVEL_BASE_EXTRA_ROCK_COUNT := 7
const LEVEL_MAX_EXTRA_ROCK_COUNT := 15
const LEVEL_ROCK_STEP_INTERVAL := 4
const ROCK_GRAVITY_INTERVAL := 0.8
const ROCK_WARNING_SECONDS := 1.8

var grid: Array = []
var candy_positions: Array[Vector2i] = []
var rock_positions: Array[Vector2i] = []
var rock_warning_timers: Dictionary = {}
var safe_path: Array[Vector2i] = []
var player_pos := Vector2i(1, 1)
var exit_pos := Vector2i(18, 8)
var current_level := 1
var candy_total := 0
var candies_collected := 0
var game_state := "playing"
var status_text := "Butun sekerleri kazip topla!"
var move_cooldown := 0.0
var gravity_timer := 0.0
var transition_timer := 0.0
var game_over_timer := 0.0
var keyboard_direction := Vector2i.ZERO
var touch_direction := Vector2i.ZERO


func _ready() -> void:
	_build_level()
	queue_redraw()


func _process(delta: float) -> void:
	if game_state == "game_over":
		game_over_timer -= delta
		if game_over_timer <= 0.0:
			_restart_level()
			return
		queue_redraw()
		return

	if game_state == "level_complete":
		transition_timer -= delta
		if transition_timer <= 0.0:
			current_level += 1
			_build_level()
		queue_redraw()
		return

	if game_state != "playing":
		queue_redraw()
		return

	_update_rock_warnings(delta)
	if game_state != "playing":
		queue_redraw()
		return

	move_cooldown = maxf(0.0, move_cooldown - delta)
	gravity_timer += delta
	var gravity_interval := _rock_gravity_interval()
	if gravity_timer >= gravity_interval:
		gravity_timer = 0.0
		_update_rocks()

	if move_cooldown <= 0.0:
		var direction := keyboard_direction
		if direction == Vector2i.ZERO:
			direction = touch_direction
		if direction != Vector2i.ZERO:
			_try_move(direction)

	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	# Keep the four-second game-over screen visible without input skipping it.
	if game_state == "game_over":
		return

	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			var direction := _key_direction(key_event.keycode)
			if direction != Vector2i.ZERO:
				keyboard_direction = direction
				if move_cooldown <= 0.0:
					_try_move(direction)
		elif not key_event.pressed:
			var released_direction := _key_direction(key_event.keycode)
			if released_direction == keyboard_direction:
				keyboard_direction = Vector2i.ZERO

	if event is InputEventScreenTouch:
		var touch_event := event as InputEventScreenTouch
		if touch_event.pressed:
			var direction := _touch_direction(touch_event.position)
			if direction != Vector2i.ZERO:
				touch_direction = direction
				if move_cooldown <= 0.0:
					_try_move(direction)
		else:
			touch_direction = Vector2i.ZERO


func _key_direction(keycode: Key) -> Vector2i:
	match keycode:
		KEY_A, KEY_LEFT:
			return Vector2i.LEFT
		KEY_D, KEY_RIGHT:
			return Vector2i.RIGHT
		KEY_W, KEY_UP:
			return Vector2i.UP
		KEY_S, KEY_DOWN:
			return Vector2i.DOWN
		_:
			return Vector2i.ZERO


func _touch_direction(point: Vector2) -> Vector2i:
	if Rect2(80, 369, 40, 24).has_point(point):
		return Vector2i.UP
	if Rect2(38, 393, 40, 24).has_point(point):
		return Vector2i.LEFT
	if Rect2(80, 393, 40, 24).has_point(point):
		return Vector2i.DOWN
	if Rect2(122, 393, 40, 24).has_point(point):
		return Vector2i.RIGHT
	return Vector2i.ZERO


func _build_level() -> void:
	# The entire playable cave is filled with soil. Objects are drawn over it;
	# no empty corridors are generated at the start of a level.
	grid.clear()
	candy_positions.clear()
	rock_positions.clear()
	rock_warning_timers.clear()
	for y in range(GRID_HEIGHT):
		var row: Array = []
		for x in range(GRID_WIDTH):
			if x == 0 or y == 0 or x == GRID_WIDTH - 1 or y == GRID_HEIGHT - 1:
				row.append("#")
			else:
				row.append("d")
		grid.append(row)

	match (current_level - 1) % 4:
		0:
			player_pos = Vector2i(1, 1)
			exit_pos = Vector2i(18, 8)
		1:
			player_pos = Vector2i(18, 1)
			exit_pos = Vector2i(1, 8)
		2:
			player_pos = Vector2i(1, 8)
			exit_pos = Vector2i(18, 1)
		_:
			player_pos = Vector2i(18, 8)
			exit_pos = Vector2i(1, 1)

	# The spawn tile is already occupied by the balloon, so it counts as dug.
	grid[player_pos.y][player_pos.x] = "."

	candies_collected = 0
	game_state = "playing"
	move_cooldown = 0.0
	gravity_timer = 0.0
	transition_timer = 0.0
	game_over_timer = 0.0
	keyboard_direction = Vector2i.ZERO
	touch_direction = Vector2i.ZERO

	var rng := RandomNumberGenerator.new()
	rng.seed = int(current_level) * 7919 + 104729
	safe_path = _make_safe_path()

	var candidates: Array[Vector2i] = []
	# Candies are deliberately placed at least two dug cells away from the
	# protected route. This prevents collecting them with a simple one-step detour.
	for y in range(2, GRID_HEIGHT - 1):
		for x in range(1, GRID_WIDTH - 1):
			var p := Vector2i(x, y)
			var cover_rock := p + Vector2i.UP
			var route_distance := 999
			for route_cell in safe_path:
				var distance: int = abs(p.x - route_cell.x) + abs(p.y - route_cell.y)
				route_distance = mini(route_distance, distance)
			if (
				route_distance >= 2
				and not safe_path.has(p)
				and not safe_path.has(cover_rock)
				and p != player_pos
				and p != exit_pos
				and cover_rock != player_pos
				and cover_rock != exit_pos
				and p.distance_to(player_pos) > 3.0
				and p.distance_to(exit_pos) > 2.0
			):
				candidates.append(p)

	candy_total = LEVEL_CANDY_COUNT
	while candy_positions.size() < candy_total and not candidates.is_empty():
		var index := rng.randi_range(0, candidates.size() - 1)
		var candy_pos: Vector2i = candidates[index]
		candidates.remove_at(index)
		var cover_rock := candy_pos + Vector2i.UP
		if (
			rock_positions.has(candy_pos)
			or candy_positions.has(candy_pos)
			or rock_positions.has(cover_rock)
			or candy_positions.has(cover_rock)
		):
			continue

		# Keep each candy reachable even though its overhead rock blocks one cell.
		candy_positions.append(candy_pos)
		rock_positions.append(cover_rock)
		var candy_accessible := _all_targets_reachable_without_pushing(player_pos)
		if not candy_accessible:
			candy_positions.erase(candy_pos)
			rock_positions.erase(cover_rock)

	assert(candy_positions.size() == candy_total, "The level must contain all required reachable candies.")

	# Add a much denser field of rocks. Each candidate is tested before it is
	# kept, so the added difficulty can never seal off a candy or the exit.
	var rock_candidates: Array[Vector2i] = []
	for y in range(2, GRID_HEIGHT - 1):
		for x in range(1, GRID_WIDTH - 1):
			var p := Vector2i(x, y)
			if (
				not safe_path.has(p)
				and p != player_pos
				and p != exit_pos
				and not candy_positions.has(p)
				and not rock_positions.has(p)
				and p.distance_to(player_pos) > 3.0
			):
				rock_candidates.append(p)

	# Never place a rock directly above the protected route.
	for i in range(rock_candidates.size() - 1, -1, -1):
		var candidate: Vector2i = rock_candidates[i]
		if safe_path.has(candidate + Vector2i.DOWN):
			rock_candidates.remove_at(i)

	var desired_extra_rocks := _extra_rock_count_for_level(current_level)
	var placed_extra_rocks := 0
	while placed_extra_rocks < desired_extra_rocks and not rock_candidates.is_empty():
		var index := rng.randi_range(0, rock_candidates.size() - 1)
		var candidate: Vector2i = rock_candidates[index]
		rock_candidates.remove_at(index)
		rock_positions.append(candidate)

		var all_targets_reachable := _all_targets_reachable_without_pushing(player_pos)
		if all_targets_reachable:
			placed_extra_rocks += 1
		else:
			rock_positions.erase(candidate)

	assert(placed_extra_rocks == desired_extra_rocks, "Every planned extra rock must be placed without blocking targets.")
	assert(rock_positions.size() == candy_positions.size() + desired_extra_rocks, "The rock count must match this level's difficulty.")
	assert(rock_positions.size() >= candy_positions.size(), "Every candy must be covered by a rock.")
	for candy_pos in candy_positions:
		assert(rock_positions.has(candy_pos + Vector2i.UP), "A candy is missing its overhead rock.")
	assert(_all_targets_reachable_without_pushing(player_pos), "A candy or the exit is unreachable in this level.")
	status_text = "Her yer toprakla kapli! Kaz ve sekerleri bul."
	queue_redraw()



func _make_safe_path() -> Array[Vector2i]:
	var path: Array[Vector2i] = [player_pos]
	var cursor := player_pos

	# A guaranteed route goes from the spawn to a varied middle row,
	# crosses the cave, then reaches the exit. All of these cells remain soil.
	var middle_row := 3 + (current_level % 4)
	if player_pos.y > exit_pos.y:
		middle_row = 6 - (current_level % 4)

	while cursor.y != middle_row:
		cursor.y += 1 if middle_row > cursor.y else -1
		path.append(cursor)

	while cursor.x != exit_pos.x:
		cursor.x += 1 if exit_pos.x > cursor.x else -1
		path.append(cursor)

	while cursor.y != exit_pos.y:
		cursor.y += 1 if exit_pos.y > cursor.y else -1
		path.append(cursor)

	return path

func _reachable_cells_without_pushing(start: Vector2i) -> Dictionary:
	# Use an indexed queue instead of pop_front(); removing the first array
	# element shifts every remaining item and made large regression batches slow.
	var frontier: Array[Vector2i] = [start]
	var frontier_index := 0
	var visited: Dictionary = {start: true}
	var blocked_rocks: Dictionary = {}
	for rock in rock_positions:
		blocked_rocks[rock] = true

	var directions: Array[Vector2i] = [
		Vector2i.UP,
		Vector2i.DOWN,
		Vector2i.LEFT,
		Vector2i.RIGHT
	]

	while frontier_index < frontier.size():
		var current: Vector2i = frontier[frontier_index]
		frontier_index += 1
		for direction in directions:
			var next := current + direction
			if not _inside_grid(next):
				continue
			if grid[next.y][next.x] == "#":
				continue
			if blocked_rocks.has(next):
				continue
			if visited.has(next):
				continue
			visited[next] = true
			frontier.append(next)

	return visited


func _is_reachable_without_pushing(start: Vector2i, target: Vector2i) -> bool:
	return _reachable_cells_without_pushing(start).has(target)


func _all_targets_reachable_without_pushing(start: Vector2i) -> bool:
	var reachable := _reachable_cells_without_pushing(start)
	if not reachable.has(exit_pos):
		return false
	for candy_pos in candy_positions:
		if not reachable.has(candy_pos):
			return false
	return true


func _inside_grid(position: Vector2i) -> bool:
	return position.x >= 0 and position.x < GRID_WIDTH and position.y >= 0 and position.y < GRID_HEIGHT


func _try_move(direction: Vector2i) -> void:
	if game_state != "playing":
		return

	var target := player_pos + direction
	if not _inside_grid(target):
		return
	if grid[target.y][target.x] == "#":
		return

	# A rock can be pushed sideways only after BOTH horizontal side cells
	# have been dug clear. Soil is never broken by the rock itself.
	if rock_positions.has(target):
		if direction.y != 0:
			return
		var left_side := target + Vector2i.LEFT
		var right_side := target + Vector2i.RIGHT
		for side in [left_side, right_side]:
			if not _inside_grid(side):
				return
			# Both neighboring cells must already be dug and completely clear.
			if (
				grid[side.y][side.x] != "."
				or rock_positions.has(side)
				or candy_positions.has(side)
				or side == exit_pos
			):
				return
		var beyond := target + direction
		rock_positions.erase(target)
		rock_positions.append(beyond)

	# Dig the soil under every collectible and under the exit as the balloon enters.
	if grid[target.y][target.x] == "d":
		grid[target.y][target.x] = "."

	if candy_positions.has(target):
		candy_positions.erase(target)
		candies_collected += 1
		status_text = "Seker: %d / %d" % [candies_collected, candy_total]

	if target == exit_pos:
		if candies_collected < candy_total:
			status_text = "Kapi kilitli! Once butun sekerleri bul."
			move_cooldown = 0.18
			return
		game_state = "level_complete"
		transition_timer = 1.35
		status_text = "Bolum tamamlandi!"
		move_cooldown = 0.0
		queue_redraw()
		return

	player_pos = target
	move_cooldown = 0.14
	queue_redraw()


func _rock_gravity_interval() -> float:
	return ROCK_GRAVITY_INTERVAL


func _rock_warning_duration() -> float:
	return ROCK_WARNING_SECONDS


func _extra_rock_count_for_level(level: int) -> int:
	var level_steps := floori(float(maxi(level - 1, 0)) / float(LEVEL_ROCK_STEP_INTERVAL))
	return mini(LEVEL_MAX_EXTRA_ROCK_COUNT, LEVEL_BASE_EXTRA_ROCK_COUNT + level_steps)



func _update_rocks() -> void:
	# Rocks fall only into cells the player has already dug out.
	# If the balloon is directly underneath, warn first instead of killing
	# immediately. The player gets time to move out from under the rock.
	for i in range(rock_positions.size() - 1, -1, -1):
		var rock: Vector2i = rock_positions[i]
		var below := rock + Vector2i.DOWN
		if not _inside_grid(below):
			continue
		if grid[below.y][below.x] != "." or rock_positions.has(below):
			continue

		if player_pos == below:
			if not rock_warning_timers.has(rock):
				rock_warning_timers[rock] = _rock_warning_duration()
			continue

		rock_warning_timers.erase(rock)
		rock_positions[i] = below


func _update_rock_warnings(delta: float) -> void:
	# The same warning duration applies on every level.
	for warning_position in rock_warning_timers.keys():
		var rock: Vector2i = warning_position
		if player_pos != rock + Vector2i.DOWN:
			rock_warning_timers.erase(rock)
			continue

		var remaining := float(rock_warning_timers[rock]) - delta
		if remaining <= 0.0:
			_lose()
			return
		rock_warning_timers[rock] = remaining



func _lose() -> void:
	game_state = "game_over"
	game_over_timer = 4.0
	status_text = "Balona tas degdi!"
	keyboard_direction = Vector2i.ZERO
	touch_direction = Vector2i.ZERO
	queue_redraw()


func _restart_level() -> void:
	_build_level()


func _draw() -> void:
	draw_rect(Rect2(0, 0, VIEW_WIDTH, VIEW_HEIGHT), Color("#18233A"))
	draw_rect(Rect2(0, 0, VIEW_WIDTH, 42), Color("#2B3A5D"))
	draw_string(ThemeDB.fallback_font, Vector2(18, 28), "PEMBE BALON", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#FFE4F3"))
	draw_string(
		ThemeDB.fallback_font,
		Vector2(360, 27),
		"SEKER %d/%d    BOLUM %d" % [candies_collected, candy_total, current_level],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		15,
		Color("#FFF0A8")
	)

	for y in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			_draw_tile(x, y, str(grid[y][x]))

	for candy in candy_positions:
		_draw_candy(Vector2(candy.x * TILE_SIZE, BOARD_TOP + candy.y * TILE_SIZE))
	for rock in rock_positions:
		var rock_screen_position := Vector2(rock.x * TILE_SIZE, BOARD_TOP + rock.y * TILE_SIZE)
		_draw_rock(rock_screen_position)
		if rock_warning_timers.has(rock):
			draw_string(
				ThemeDB.fallback_font,
				rock_screen_position + Vector2(12, 12),
				"!",
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				18,
				Color("#FFE36D")
			)
	_draw_exit(Vector2(exit_pos.x * TILE_SIZE, BOARD_TOP + exit_pos.y * TILE_SIZE))
	_draw_balloon()
	_draw_bottom_controls()
	draw_string(ThemeDB.fallback_font, Vector2(180, 402), "WASD / OK TUSLARI", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#EAF0FF"))
	draw_string(ThemeDB.fallback_font, Vector2(470, 402), "TOPRAGI KAZ!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#FFC98F"))

	if game_state == "game_over":
		_draw_message("OYUN BITTI", "4 saniye sonra otomatik yeniden baslayacak.")
	elif game_state == "level_complete":
		_draw_message("BOLUM TAMAMLANDI!", "Yeni magara hazirlaniyor...")


func _draw_tile(x: int, y: int, tile: String) -> void:
	var position := Vector2(x * TILE_SIZE, BOARD_TOP + y * TILE_SIZE)
	var rect := Rect2(position, Vector2(TILE_SIZE, TILE_SIZE))

	if tile == "#":
		draw_rect(rect, Color("#354665"))
		draw_rect(Rect2(position + Vector2(2, 2), Vector2(28, 5)), Color("#7085AF"))
		draw_rect(Rect2(position + Vector2(3, 10), Vector2(24, 4)), Color("#4B5F87"))
		draw_rect(Rect2(position + Vector2(5, 23), Vector2(22, 5)), Color("#263552"))
	elif tile == "d":
		draw_rect(rect, Color("#A85F38"))
		draw_rect(Rect2(position + Vector2(3, 4), Vector2(7, 4)), Color("#E49A55"))
		draw_rect(Rect2(position + Vector2(18, 9), Vector2(8, 5)), Color("#70412F"))
		draw_rect(Rect2(position + Vector2(8, 22), Vector2(6, 4)), Color("#D88A4E"))
		draw_rect(Rect2(position + Vector2(24, 25), Vector2(4, 3)), Color("#683B2F"))
	else:
		draw_rect(rect, Color("#24324E"))



func _draw_rock(position: Vector2) -> void:
	var points := PackedVector2Array([
		position + Vector2(6, 26), position + Vector2(4, 17),
		position + Vector2(10, 7), position + Vector2(20, 4),
		position + Vector2(28, 12), position + Vector2(27, 25),
		position + Vector2(17, 29)
	])
	draw_colored_polygon(points, Color("#8298B8"))
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, Color("#3C5278"), 2.0, true)
	draw_rect(Rect2(position + Vector2(10, 9), Vector2(9, 4)), Color("#E2F0FF"))
	draw_rect(Rect2(position + Vector2(6, 17), Vector2(5, 5)), Color("#5B7198"))
	draw_rect(Rect2(position + Vector2(20, 20), Vector2(5, 4)), Color("#4C6288"))
	draw_rect(Rect2(position + Vector2(17, 7), Vector2(4, 3)), Color("#B8D7F7"))


func _draw_candy(position: Vector2) -> void:
	var center := position + Vector2(16, 16)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-13, -6), center + Vector2(-19, -11),
		center + Vector2(-18, 1), center + Vector2(-13, 6)
	]), Color("#FFE36D"))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(13, -6), center + Vector2(19, -11),
		center + Vector2(18, 1), center + Vector2(13, 6)
	]), Color("#FFE36D"))
	draw_rect(Rect2(center - Vector2(14, 10), Vector2(28, 20)), Color("#D92F83"))
	draw_rect(Rect2(center - Vector2(12, 8), Vector2(24, 16)), Color("#FF55A5"))
	draw_rect(Rect2(center - Vector2(7, 6), Vector2(14, 12)), Color("#FFF0CE"))
	draw_rect(Rect2(center - Vector2(4, 5), Vector2(4, 4)), Color("#FFFFFF"))
	draw_rect(Rect2(center + Vector2(5, -6), Vector2(3, 3)), Color("#FFB8D9"))


func _draw_exit(position: Vector2) -> void:
	var base := position + Vector2(4, 2)
	var door_color := Color("#A98AF7") if candies_collected < candy_total else Color("#39DFA5")
	draw_rect(Rect2(base, Vector2(24, 29)), Color("#293454"))
	draw_rect(Rect2(base + Vector2(2, 2), Vector2(20, 27)), door_color)
	draw_rect(Rect2(base + Vector2(5, 7), Vector2(14, 21)), Color("#26324D"))
	draw_rect(Rect2(base + Vector2(8, 11), Vector2(8, 17)), Color("#485B82"))
	draw_circle(base + Vector2(18, 19), 2, Color("#FFE36D"))
	draw_rect(Rect2(base + Vector2(5, 4), Vector2(5, 2)), Color("#F4E8FF"))


func _draw_balloon() -> void:
	var center := Vector2(
		player_pos.x * TILE_SIZE + TILE_SIZE / 2,
		BOARD_TOP + player_pos.y * TILE_SIZE + TILE_SIZE / 2
	)
	draw_line(center + Vector2(0, 10), center + Vector2(2, 22), Color("#FFF0F8"), 2.0)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-4, 10), center + Vector2(4, 10), center + Vector2(0, 16)
	]), Color("#E83E91"))
	draw_circle(center, 14, Color("#8D286C"))
	draw_circle(center, 12, Color("#FF5AA5"))
	draw_circle(center + Vector2(-4, -5), 3.5, Color("#FFEAF5"))
	draw_circle(center + Vector2(-3, 1), 1.5, Color("#48253C"))
	draw_circle(center + Vector2(4, 1), 1.5, Color("#48253C"))
	draw_line(center + Vector2(-3, 6), center + Vector2(3, 6), Color("#A92D70"), 1.5)
	draw_rect(Rect2(center + Vector2(3, -8), Vector2(3, 3)), Color("#FFFFFF"))


func _draw_bottom_controls() -> void:
	draw_rect(Rect2(0, BOARD_BOTTOM, VIEW_WIDTH, VIEW_HEIGHT - BOARD_BOTTOM), Color("#2B3A5D"))
	draw_rect(Rect2(0, BOARD_BOTTOM, VIEW_WIDTH, 2), Color("#615776"))
	_draw_control_button(Rect2(80, 369, 40, 24), "^")
	_draw_control_button(Rect2(38, 393, 40, 24), "<")
	_draw_control_button(Rect2(80, 393, 40, 24), "v")
	_draw_control_button(Rect2(122, 393, 40, 24), ">")


func _draw_control_button(rect: Rect2, label: String) -> void:
	draw_rect(rect, Color("#40557D"))
	draw_rect(Rect2(rect.position + Vector2(2, 2), rect.size - Vector2(4, 4)), Color("#617BA8"))
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(14, 18), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#FFFFFF"))


func _draw_message(title: String, subtitle: String) -> void:
	draw_rect(Rect2(70, 142, 500, 116), Color(0.08, 0.06, 0.14, 0.94))
	draw_rect(Rect2(70, 142, 500, 116), Color("#F4B9DC"), false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(112, 190), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color("#FFE4F3"))
	draw_string(ThemeDB.fallback_font, Vector2(112, 222), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f4edf8"))

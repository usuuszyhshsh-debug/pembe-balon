extends Node2D

const TILE_SIZE := 32
const GRID_WIDTH := 20
const GRID_HEIGHT := 10
const BOARD_TOP := 46
const BOARD_BOTTOM := BOARD_TOP + GRID_HEIGHT * TILE_SIZE
const VIEW_WIDTH := 640
const VIEW_HEIGHT := 424

var grid: Array = []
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
var keyboard_direction := Vector2i.ZERO
var touch_direction := Vector2i.ZERO


func _ready() -> void:
	_build_level()
	queue_redraw()


func _process(delta: float) -> void:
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

	move_cooldown = maxf(0.0, move_cooldown - delta)
	gravity_timer += delta
	var gravity_interval := maxf(0.25, 0.72 - float(current_level - 1) * 0.012)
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
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if game_state == "game_over":
				if key_event.keycode == KEY_R or key_event.keycode == KEY_ENTER or key_event.keycode == KEY_SPACE:
					_restart_level()
				return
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
			if game_state == "game_over":
				_restart_level()
				return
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
	# Every new cave begins packed with diggable earth.
	grid.clear()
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
	candies_collected = 0
	game_state = "playing"
	move_cooldown = 0.0
	gravity_timer = 0.0
	transition_timer = 0.0
	keyboard_direction = Vector2i.ZERO
	touch_direction = Vector2i.ZERO

	var rng := RandomNumberGenerator.new()
	# A different deterministic layout for every level, including after level 20.
	rng.seed = int(current_level) * 7919 + 104729

	# Clear only a tiny entrance and a winding route. Most of the cave stays earthy.
	var entrance_x := player_pos.x
	var entrance_y := player_pos.y
	if entrance_x > int(GRID_WIDTH / 2):
		entrance_x -= 1
	if entrance_y > int(GRID_HEIGHT / 2):
		entrance_y -= 1
	_carve_rect(entrance_x, entrance_y, 2, 2)
	_carve_route(rng)
	_carve_side_chambers(rng)

	# Place candies inside un-dug earth so the balloon must dig to collect them.
	var candy_candidates: Array[Vector2i] = []
	for y in range(1, GRID_HEIGHT - 1):
		for x in range(1, GRID_WIDTH - 1):
			var candidate := Vector2i(x, y)
			if grid[y][x] == "d" and candidate.distance_to(player_pos) > 4.0 and candidate.distance_to(exit_pos) > 1.0:
				candy_candidates.append(candidate)

	candy_total = mini(5 + int(floor(float(current_level - 1) / 3.0)), 10)
	for i in range(mini(candy_total, candy_candidates.size())):
		var candy_index := rng.randi_range(0, candy_candidates.size() - 1)
		var candy_pos: Vector2i = candy_candidates[candy_index]
		candy_candidates.remove_at(candy_index)
		_set_tile(candy_pos, "c")

	# Put rocks just above open tunnel cells, ready to fall when the floor is dug away.
	var rock_candidates: Array[Vector2i] = []
	for y in range(1, GRID_HEIGHT - 2):
		for x in range(2, GRID_WIDTH - 2):
			var candidate := Vector2i(x, y)
			if grid[y][x] == "d" and grid[y + 1][x] == "." and candidate.distance_to(player_pos) > 3.0 and candidate.distance_to(exit_pos) > 1.0:
				rock_candidates.append(candidate)

	var rock_count := mini(4 + int(floor(float(current_level) / 2.0)), 12)
	while rock_candidates.size() < rock_count:
		var shaft_x := rng.randi_range(2, GRID_WIDTH - 3)
		var shaft_y := rng.randi_range(2, GRID_HEIGHT - 3)
		if grid[shaft_y][shaft_x] == "d" and grid[shaft_y + 1][shaft_x] == "d":
			grid[shaft_y + 1][shaft_x] = "."
			rock_candidates.append(Vector2i(shaft_x, shaft_y))

	for i in range(mini(rock_count, rock_candidates.size())):
		var rock_index := rng.randi_range(0, rock_candidates.size() - 1)
		var rock_pos: Vector2i = rock_candidates[rock_index]
		rock_candidates.remove_at(rock_index)
		if grid[rock_pos.y][rock_pos.x] == "d":
			_set_tile(rock_pos, "o")

	# The door is always visible at the far end of the cave.
	_set_tile(exit_pos, "e")
	status_text = "Topragi kazarak sekerleri bul ve kapiya ulas!"
	queue_redraw()


func _carve_route(rng: RandomNumberGenerator) -> void:
	var cursor := player_pos
	var style := current_level % 6
	var horizontal_bias := 0.25 + float(style) * 0.10

	while cursor != exit_pos:
		var can_move_x := cursor.x != exit_pos.x
		var can_move_y := cursor.y != exit_pos.y
		var move_x := false

		if can_move_x and can_move_y:
			move_x = rng.randf() < horizontal_bias
		elif can_move_x:
			move_x = true

		if move_x:
			cursor.x += 1 if exit_pos.x > cursor.x else -1
		else:
			cursor.y += 1 if exit_pos.y > cursor.y else -1

		_set_tile(cursor, ".")
		# Different levels have different corridor shapes and widths.
		if style == 1 or style == 4:
			if rng.randf() < 0.48:
				_set_tile(cursor + Vector2i(0, 1), ".")
		elif style == 2 or style == 5:
			if rng.randf() < 0.38:
				_set_tile(cursor + Vector2i(1, 0), ".")

func _carve_side_chambers(rng: RandomNumberGenerator) -> void:
	var chamber_count := 2 + (current_level % 4)
	for i in range(chamber_count):
		var chamber_x := rng.randi_range(2, GRID_WIDTH - 6)
		var chamber_y := rng.randi_range(2, GRID_HEIGHT - 4)
		var chamber_width := rng.randi_range(2, 4)
		var chamber_height := rng.randi_range(1, 2)
		_carve_rect(chamber_x, chamber_y, chamber_width, chamber_height)


func _carve_rect(start_x: int, start_y: int, width: int, height: int) -> void:
	for y in range(start_y, start_y + height):
		for x in range(start_x, start_x + width):
			if x > 0 and x < GRID_WIDTH - 1 and y > 0 and y < GRID_HEIGHT - 1:
				grid[y][x] = "."


func _set_tile(position: Vector2i, value: String) -> void:
	if position.x > 0 and position.x < GRID_WIDTH - 1 and position.y > 0 and position.y < GRID_HEIGHT - 1:
		grid[position.y][position.x] = value


func _inside_grid(position: Vector2i) -> bool:
	return position.x >= 0 and position.x < GRID_WIDTH and position.y >= 0 and position.y < GRID_HEIGHT


func _try_move(direction: Vector2i) -> void:
	if game_state != "playing":
		return

	var target := player_pos + direction
	if not _inside_grid(target):
		return

	var tile: String = str(grid[target.y][target.x])
	if tile == "#":
		return

	if tile == "o":
		if direction.y != 0:
			return
		var beyond := target + direction
		if not _inside_grid(beyond) or grid[beyond.y][beyond.x] != ".":
			return
		grid[target.y][target.x] = "."
		grid[beyond.y][beyond.x] = "o"
	elif tile == "d":
		# Walking into earth digs it away.
		grid[target.y][target.x] = "."
	elif tile == "c":
		grid[target.y][target.x] = "."
		candies_collected += 1
		status_text = "Seker: %d / %d" % [candies_collected, candy_total]
	elif tile == "e":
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


func _update_rocks() -> void:
	# Bottom-to-top ordering lets a falling rock move only one tile per tick.
	for y in range(GRID_HEIGHT - 2, 0, -1):
		for x in range(1, GRID_WIDTH - 1):
			if grid[y][x] != "o":
				continue

			var below := Vector2i(x, y + 1)
			var below_tile: String = str(grid[below.y][below.x])

			if below_tile == ".":
				if player_pos == below:
					_lose()
					return
				grid[y][x] = "."
				grid[below.y][below.x] = "o"
				continue

			# Rocks can roll off other rocks or candies into a free diagonal space.
			if below_tile == "o" or below_tile == "c":
				for side in [-1, 1]:
					var side_cell := Vector2i(x + side, y)
					var diagonal_cell := Vector2i(x + side, y + 1)
					if grid[side_cell.y][side_cell.x] == "." and grid[diagonal_cell.y][diagonal_cell.x] == ".":
						if player_pos == diagonal_cell:
							_lose()
							return
						grid[y][x] = "."
						grid[diagonal_cell.y][diagonal_cell.x] = "o"
						break


func _lose() -> void:
	game_state = "game_over"
	status_text = "Balona tas degdi!"
	keyboard_direction = Vector2i.ZERO
	touch_direction = Vector2i.ZERO
	queue_redraw()


func _restart_level() -> void:
	_build_level()


func _draw() -> void:
	draw_rect(Rect2(0, 0, VIEW_WIDTH, VIEW_HEIGHT), Color("#151323"))
	draw_rect(Rect2(0, 0, VIEW_WIDTH, 42), Color("#24213a"))
	draw_string(ThemeDB.fallback_font, Vector2(18, 28), "PEMBE BALON", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("#ffd8ec"))
	draw_string(
		ThemeDB.fallback_font,
		Vector2(360, 27),
		"SEKER %d/%d    BOLUM %d" % [candies_collected, candy_total, current_level],
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		15,
		Color("#f5e9b8")
	)

	for y in range(GRID_HEIGHT):
		for x in range(GRID_WIDTH):
			_draw_tile(x, y, str(grid[y][x]))

	_draw_balloon()
	_draw_bottom_controls()
	draw_string(ThemeDB.fallback_font, Vector2(180, 402), "WASD / OK TUSLARI", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#ded9ef"))
	draw_string(ThemeDB.fallback_font, Vector2(470, 402), "TOPRAGI KAZ!", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f4c7a7"))

	if game_state == "game_over":
		_draw_message("OYUN BITTI", "Tekrar baslamak icin R veya ekrana dokun.")
	elif game_state == "level_complete":
		_draw_message("BOLUM TAMAMLANDI!", "Yeni magara hazirlaniyor...")


func _draw_tile(x: int, y: int, tile: String) -> void:
	var position := Vector2(x * TILE_SIZE, BOARD_TOP + y * TILE_SIZE)
	var rect := Rect2(position, Vector2(TILE_SIZE, TILE_SIZE))

	match tile:
		"#":
			draw_rect(rect, Color("#29283b"))
			draw_rect(Rect2(position + Vector2(2, 2), Vector2(28, 5)), Color("#555269"))
			draw_rect(Rect2(position + Vector2(3, 10), Vector2(24, 4)), Color("#3b394f"))
			draw_rect(Rect2(position + Vector2(5, 23), Vector2(22, 5)), Color("#1c1b2a"))
		"d":
			draw_rect(rect, Color("#765039"))
			draw_rect(Rect2(position + Vector2(3, 4), Vector2(7, 4)), Color("#a06d45"))
			draw_rect(Rect2(position + Vector2(18, 9), Vector2(8, 5)), Color("#563a32"))
			draw_rect(Rect2(position + Vector2(8, 22), Vector2(6, 4)), Color("#a6784b"))
			draw_rect(Rect2(position + Vector2(24, 25), Vector2(4, 3)), Color("#4f382f"))
		"o":
			_draw_rock(position)
		"c":
			_draw_candy(position)
		"e":
			_draw_exit(position)
		_:
			draw_rect(rect, Color("#211f32"))


func _draw_rock(position: Vector2) -> void:
	var points := PackedVector2Array([
		position + Vector2(6, 26), position + Vector2(4, 17),
		position + Vector2(10, 7), position + Vector2(20, 4),
		position + Vector2(28, 12), position + Vector2(27, 25),
		position + Vector2(17, 29)
	])
	draw_colored_polygon(points, Color("#8e929e"))
	draw_rect(Rect2(position + Vector2(10, 9), Vector2(9, 4)), Color("#c8c9cb"))
	draw_rect(Rect2(position + Vector2(6, 17), Vector2(5, 5)), Color("#6d7180"))
	draw_rect(Rect2(position + Vector2(20, 20), Vector2(5, 4)), Color("#626776"))


func _draw_candy(position: Vector2) -> void:
	var center := position + Vector2(16, 16)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-13, -6), center + Vector2(-19, -11),
		center + Vector2(-18, 1), center + Vector2(-13, 6)
	]), Color("#ffe6a8"))
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(13, -6), center + Vector2(19, -11),
		center + Vector2(18, 1), center + Vector2(13, 6)
	]), Color("#ffe6a8"))
	draw_rect(Rect2(center - Vector2(13, 9), Vector2(26, 18)), Color("#ff6ba9"))
	draw_rect(Rect2(center - Vector2(7, 6), Vector2(14, 12)), Color("#ffd0e3"))
	draw_rect(Rect2(center - Vector2(4, 5), Vector2(4, 4)), Color("#ffffff"))


func _draw_exit(position: Vector2) -> void:
	var base := position + Vector2(5, 3)
	var door_color := Color("#8b72a8") if candies_collected < candy_total else Color("#69c98b")
	draw_rect(Rect2(base, Vector2(22, 28)), door_color)
	draw_rect(Rect2(base + Vector2(4, 7), Vector2(14, 21)), Color("#29243d"))
	draw_rect(Rect2(base + Vector2(7, 11), Vector2(8, 17)), Color("#514260"))
	draw_circle(base + Vector2(17, 19), 2, Color("#ffe59a"))


func _draw_balloon() -> void:
	var center := Vector2(
		player_pos.x * TILE_SIZE + TILE_SIZE / 2,
		BOARD_TOP + player_pos.y * TILE_SIZE + TILE_SIZE / 2
	)
	draw_line(center + Vector2(0, 10), center + Vector2(2, 21), Color("#ffe6f1"), 1.5)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-3, 10), center + Vector2(3, 10), center + Vector2(0, 15)
	]), Color("#f58ab9"))
	draw_circle(center, 12, Color("#ff72b1"))
	draw_circle(center + Vector2(-4, -5), 3, Color("#ffd6e8"))
	draw_circle(center + Vector2(-3, 1), 1.5, Color("#48253c"))
	draw_circle(center + Vector2(4, 1), 1.5, Color("#48253c"))
	draw_line(center + Vector2(-3, 6), center + Vector2(3, 6), Color("#9c315e"), 1.2)


func _draw_bottom_controls() -> void:
	draw_rect(Rect2(0, BOARD_BOTTOM, VIEW_WIDTH, VIEW_HEIGHT - BOARD_BOTTOM), Color("#24213a"))
	draw_rect(Rect2(0, BOARD_BOTTOM, VIEW_WIDTH, 2), Color("#615776"))
	_draw_control_button(Rect2(80, 369, 40, 24), "^")
	_draw_control_button(Rect2(38, 393, 40, 24), "<")
	_draw_control_button(Rect2(80, 393, 40, 24), "v")
	_draw_control_button(Rect2(122, 393, 40, 24), ">")


func _draw_control_button(rect: Rect2, label: String) -> void:
	draw_rect(rect, Color("#4a4563"))
	draw_rect(Rect2(rect.position + Vector2(2, 2), rect.size - Vector2(4, 4)), Color("#706887"))
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(14, 18), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#fff1fb"))


func _draw_message(title: String, subtitle: String) -> void:
	draw_rect(Rect2(70, 142, 500, 116), Color(0.08, 0.06, 0.14, 0.94))
	draw_rect(Rect2(70, 142, 500, 116), Color("#e5b7d0"), false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(112, 190), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color("#ffd4e7"))
	draw_string(ThemeDB.fallback_font, Vector2(112, 222), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#f4edf8"))

extends Node2D

var GameSettings = preload("res://scripts/game_settings.gd")

@export var cell_size: int = 32
@export var grid_line_color: Color = Color(1.0, 1.0, 1.0, 0.09)
@export var preview_valid_color: Color = Color(0.35, 1.0, 0.55, 0.5)
@export var preview_invalid_color: Color = Color(1.0, 0.25, 0.2, 0.45)
@export var legal_hint_color: Color = Color(1.0, 1.0, 1.0, 0.32)

var game_state: Node
var preview_visual_origin = Vector2.ZERO
var preview_target_origin = Vector2.ZERO
var preview_visual_initialized = false
var last_preview_valid = true
var invalid_feedback_start_msec = -100000
var placement_anim_start_msec = -100000

const PREVIEW_SNAP_SPEED = 18.0
const INVALID_FEEDBACK_MS = 260
const PLACEMENT_POP_MS = 360

func _ready():
	game_state = get_parent()
	game_state.board_changed.connect(_on_board_changed)
	game_state.placement_preview_updated.connect(_on_preview_updated)
	game_state.staged_updated.connect(_on_staged_updated)
	game_state.last_placed_updated.connect(_on_last_placed_updated)
	queue_redraw()

func _process(delta):
	if not preview_visual_initialized:
		return
	var next_origin = preview_visual_origin.lerp(preview_target_origin, min(1.0, delta * PREVIEW_SNAP_SPEED))
	if next_origin.distance_to(preview_target_origin) < 0.015:
		next_origin = preview_target_origin
	if next_origin != preview_visual_origin:
		preview_visual_origin = next_origin
		queue_redraw()
	elif game_state and not game_state.game_over:
		var now = Time.get_ticks_msec()
		var placement_active = now - placement_anim_start_msec < PLACEMENT_POP_MS
		var invalid_active = now - invalid_feedback_start_msec < INVALID_FEEDBACK_MS
		if placement_active or invalid_active or game_state.has_preview_cells():
			queue_redraw()

func _draw():
	if not game_state:
		return
	var board_pixel_size = game_state.BOARD_SIZE * cell_size
	var board_rect = Rect2(0, 0, board_pixel_size, board_pixel_size)
	draw_rect(Rect2(-8, -8, board_pixel_size + 16, board_pixel_size + 16), GameSettings.theme_color("shadow"), true)
	draw_rect(board_rect, GameSettings.theme_color("board"), true)
	_draw_gate_markers()
	_draw_occupied_cells()
	_draw_placement_pop()
	_draw_legal_hints()
	_draw_preview_cells()
	_draw_last_placed_cells()
	_draw_grid(board_pixel_size)
	draw_rect(board_rect, GameSettings.theme_color("board_border"), false, 2.0)

func _draw_grid(board_pixel_size: int):
	for x in range(game_state.BOARD_SIZE + 1):
		var line_x = x * cell_size
		var width = 2.0 if x % 5 == 0 else 1.0
		var color = GameSettings.theme_color("grid_major") if x % 5 == 0 else GameSettings.theme_color("grid_minor")
		draw_line(Vector2(line_x, 0), Vector2(line_x, board_pixel_size), color, width)
	for y in range(game_state.BOARD_SIZE + 1):
		var line_y = y * cell_size
		var width = 2.0 if y % 5 == 0 else 1.0
		var color = GameSettings.theme_color("grid_major") if y % 5 == 0 else GameSettings.theme_color("grid_minor")
		draw_line(Vector2(0, line_y), Vector2(board_pixel_size, line_y), color, width)

func _draw_gate_markers():
	for player_index in range(game_state.num_players):
		var cell = game_state.gate_corners[player_index]
		var color = game_state.player_colors[player_index]
		var rect = Rect2(cell.x * cell_size + 2, cell.y * cell_size + 2, cell_size - 4, cell_size - 4)
		var fill = color
		fill.a = 0.18
		draw_rect(rect, fill, true)
		draw_rect(rect, color, false, 2.0)

func _draw_occupied_cells():
	if game_state.board.is_empty():
		return
	var board_data = game_state.board
	for y in range(game_state.BOARD_SIZE):
		for x in range(game_state.BOARD_SIZE):
			var player = board_data[y][x]
			if player == -1:
				continue
			_draw_occupied_cell(x, y, player)

func _draw_occupied_cell(x: int, y: int, player: int):
	var color = game_state.player_colors[player]
	var rect = Rect2(x * cell_size + 2, y * cell_size + 2, cell_size - 4, cell_size - 4)
	draw_rect(rect, color, true)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x, max(2.0, rect.size.y * 0.22))), color.lightened(0.22), true)
	draw_rect(rect, Color(0.0, 0.0, 0.0, 0.28), false, 1.0)

func _draw_legal_hints():
	if game_state.game_over or not game_state.has_method("get_legal_hint_cells"):
		return
	var hints = game_state.get_legal_hint_cells()
	if hints.is_empty():
		return
	var now = Time.get_ticks_msec()
	var pulse = 0.5 + 0.5 * sin(float(now) * 0.006)
	var player_color = game_state.player_colors[game_state.current_player]
	for cell in hints:
		if not game_state._is_in_bounds(cell):
			continue
		var center = Vector2(cell.x * cell_size + cell_size * 0.5, cell.y * cell_size + cell_size * 0.5)
		var radius = max(3.0, cell_size * (0.08 + pulse * 0.035))
		var fill = player_color
		fill.a = 0.18 + pulse * 0.08
		var outline = legal_hint_color
		outline.a = 0.24 + pulse * 0.14
		draw_circle(center, radius + 3.0, fill)
		draw_circle(center, radius, outline)

func _draw_preview_cells():
	var draw_origin = preview_visual_origin
	var actual_origin = game_state.preview_position
	var cells = game_state.selected_glyph_cells
	if game_state.staged:
		draw_origin = Vector2(game_state.staged_position.x, game_state.staged_position.y)
		actual_origin = game_state.staged_position
		cells = game_state.staged_cells
	if cells.is_empty():
		return
	var preview_color = preview_invalid_color
	var outline = Color.html("#ff665a")
	var now = Time.get_ticks_msec()
	var pulse = 0.5 + 0.5 * sin(float(now) * 0.009)
	if game_state.staged:
		preview_color = Color(1.0, 0.86, 0.25, 0.62)
		outline = Color.html("#f6c64a")
	elif game_state.preview_valid:
		preview_color = preview_valid_color
		outline = Color.html("#69ff91")
		preview_color.a = 0.42 + pulse * 0.14
	else:
		preview_color.a = 0.34 + pulse * 0.16
	var shake = Vector2.ZERO
	if not game_state.preview_valid and not game_state.staged:
		var shake_age = now - invalid_feedback_start_msec
		if shake_age >= 0 and shake_age < INVALID_FEEDBACK_MS:
			var shake_t = 1.0 - float(shake_age) / float(INVALID_FEEDBACK_MS)
			shake.x = sin(float(shake_age) * 0.12) * cell_size * 0.16 * shake_t
	for offset in cells:
		var actual_cell = actual_origin + offset
		if not game_state._is_in_bounds(actual_cell):
			continue
		var visual_cell = draw_origin + Vector2(offset.x, offset.y)
		var rect = Rect2(visual_cell.x * cell_size + 2 + shake.x, visual_cell.y * cell_size + 2 + shake.y, cell_size - 4, cell_size - 4)
		draw_rect(rect, preview_color, true)
		draw_rect(rect, outline, false, 2.0)
	var anchor_cell = actual_origin + game_state.selected_anchor_cell
	if game_state._is_in_bounds(anchor_cell):
		var visual_anchor = draw_origin + Vector2(game_state.selected_anchor_cell.x, game_state.selected_anchor_cell.y)
		var radius = max(3.0, cell_size * (0.14 + pulse * 0.035))
		var center = Vector2(visual_anchor.x * cell_size + cell_size * 0.5 + shake.x, visual_anchor.y * cell_size + cell_size * 0.5 + shake.y)
		draw_circle(center, radius, Color.WHITE)
		draw_circle(center, max(2.0, radius * 0.56), GameSettings.theme_color("anchor_dot"))

func _draw_placement_pop():
	var now = Time.get_ticks_msec()
	var age = now - placement_anim_start_msec
	if age < 0 or age > PLACEMENT_POP_MS:
		return
	if game_state.last_placed_player < 0 or game_state.last_placed_player >= game_state.player_colors.size():
		return
	var base_color = game_state.player_colors[game_state.last_placed_player]
	for i in range(game_state.last_placed_cells.size()):
		var cell = game_state.last_placed_cells[i]
		if not game_state._is_in_bounds(cell):
			continue
		var delayed_age = age - i * 26
		if delayed_age < 0:
			continue
		var t = clamp(float(delayed_age) / 220.0, 0.0, 1.0)
		var grow = sin(t * PI)
		var inset = 2.0 - grow * 4.0
		var alpha = max(0.0, 1.0 - float(delayed_age) / float(PLACEMENT_POP_MS))
		var rect = Rect2(cell.x * cell_size + 2 + inset, cell.y * cell_size + 2 + inset, cell_size - 4 - inset * 2.0, cell_size - 4 - inset * 2.0)
		var flash = base_color.lightened(0.28)
		flash.a = 0.34 * alpha
		draw_rect(rect, flash, true)
		draw_rect(rect, Color(1.0, 1.0, 1.0, 0.82 * alpha), false, 2.0)

func _draw_last_placed_cells():
	var now = Time.get_ticks_msec()
	var age = now - placement_anim_start_msec
	var pulse = 0.0
	if age >= 0 and age < PLACEMENT_POP_MS:
		pulse = 1.0 - float(age) / float(PLACEMENT_POP_MS)
	for cell in game_state.last_placed_cells:
		if not game_state._is_in_bounds(cell):
			continue
		var inset = 3.0 - pulse * 2.0
		var rect = Rect2(cell.x * cell_size + inset, cell.y * cell_size + inset, cell_size - inset * 2.0, cell_size - inset * 2.0)
		draw_rect(rect, Color(1.0, 1.0, 1.0, 0.66 + pulse * 0.26), false, 2.0 + pulse)

func _on_board_changed():
	queue_redraw()

func _on_preview_updated(position, valid):
	var next_target = Vector2(position.x, position.y)
	if not preview_visual_initialized:
		preview_visual_origin = next_target
		preview_visual_initialized = true
	if not valid and (last_preview_valid or next_target != preview_target_origin):
		invalid_feedback_start_msec = Time.get_ticks_msec()
	preview_target_origin = next_target
	last_preview_valid = valid
	queue_redraw()

func _on_staged_updated():
	queue_redraw()

func _on_last_placed_updated():
	placement_anim_start_msec = Time.get_ticks_msec()
	queue_redraw()

func get_board_cell_at_pointer():
	return viewport_to_board(get_viewport().get_mouse_position())

func viewport_to_board(viewport_position: Vector2):
	return local_to_board(get_global_transform_with_canvas().affine_inverse() * viewport_position)

func local_to_board(local_position: Vector2):
	if not is_local_position_on_board(local_position):
		return null
	return screen_to_board(local_position)

func is_local_position_on_board(local_position: Vector2) -> bool:
	if not game_state:
		return false
	var board_size = game_state.BOARD_SIZE * cell_size
	return local_position.x >= 0.0 and local_position.x < board_size and local_position.y >= 0.0 and local_position.y < board_size

func screen_to_board(local_mouse_pos: Vector2) -> Vector2i:
	var x = int(floor(local_mouse_pos.x / float(cell_size)))
	var y = int(floor(local_mouse_pos.y / float(cell_size)))
	return Vector2i(x, y)

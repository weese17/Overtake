extends Node2D

const BOARD_SIZE = 20
const GATE_DISTANCE = 0
const PLAYER_NAMES = ["Blue", "Red", "Green", "Gold"]
const PLAYER_DOCK_SCRIPT = preload("res://scripts/player_dock.gd")
const KEY_BINDINGS_PANEL_SCRIPT = preload("res://scripts/key_bindings_panel.gd")
const GAME_SETTINGS = preload("res://scripts/game_settings.gd")
const RANKED_RULES = preload("res://scripts/ranked_rules.gd")
const AI_TRAINER = preload("res://scripts/ai_trainer.gd")
const TIMER_UI_UPDATE_MS = 250
const FLAT_DIRS = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
const CORNER_DIRS = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]

var player_colors = [
	Color(0.2, 0.5, 1.0),
	Color(1.0, 0.3, 0.2),
	Color(0.2, 0.8, 0.2),
	Color(1.0, 0.8, 0.0),
]

var gate_corners = [
	Vector2i(0, 0),
	Vector2i(BOARD_SIZE - 1, 0),
	Vector2i(BOARD_SIZE - 1, BOARD_SIZE - 1),
	Vector2i(0, BOARD_SIZE - 1),
]

var board = []
var num_players = 2
var current_player = 0
var player_glyph_trays = []
var player_has_placed_first = []
var player_out_of_moves = []
var turns_taken = 0
var game_over = false

var bot_players = []
var bot_difficulty = []
var is_bot_turn = false
var match_ranked = false
var match_queue = "casual"
var match_timer_enabled = false
var match_time_control = {}
var match_mode_name = "Local Match"
var match_end_reason = ""
var match_draw = false
var timed_out_player = -1
var ai_trainer_enabled = false
var ai_trainer_profile_id = "player"
var ai_trainer_brutal = false

var GlyphData = preload("res://scripts/glyph_data.gd")
var glyph_data = GlyphData.new()

var selected_glyph_cells = []
var selected_glyph_index = 0
var selected_anchor_cell = Vector2i.ZERO
var preview_position = Vector2i(10, 10)
var preview_valid = false

var staged = false
var staged_cells = []
var staged_position = Vector2i.ZERO

var last_placed_cells = []
var last_placed_player = -1
var status_message = ""
var player_move_time_ms = []
var player_placed_cells = []
var player_last_turn = []
var player_time_remaining_ms = []
var turn_started_msec = 0
var last_timer_ui_emit_msec = 0
var legal_hint_cells_cache = []
var legal_hint_cache_dirty = true

signal board_changed
signal turn_changed(player_index)
signal placement_preview_updated(position, valid)
signal game_finished(winner_index)
signal staged_updated
signal last_placed_updated
signal status_message_changed(message)
signal timers_updated

func _ready():
	GAME_SETTINGS.apply_saved_screen_ratio()
	player_colors = GAME_SETTINGS.load_player_colors()
	if bot_players.is_empty():
		bot_players = [false, true]
		bot_difficulty = [0, 1]
	if match_time_control.is_empty():
		match_time_control = RANKED_RULES.time_control_for(num_players, match_ranked)
	_ensure_background()
	_configure_layout()
	get_viewport().size_changed.connect(_configure_layout)
	reset_game()

func _process(_delta):
	if match_timer_enabled and not game_over:
		if get_player_time_remaining_ms(current_player) <= 0:
			_finish_on_timeout(current_player)
			return
	if not game_over:
		var now = Time.get_ticks_msec()
		if now - last_timer_ui_emit_msec >= TIMER_UI_UPDATE_MS:
			last_timer_ui_emit_msec = now
			timers_updated.emit()

func _ensure_background():
	var background = get_node_or_null("Background")
	if not background:
		background = ColorRect.new()
		background.name = "Background"
		add_child(background)
		move_child(background, 0)
	background.color = GAME_SETTINGS.get_background_color()
	var side_panel = get_node_or_null("SidePanel")
	if side_panel:
		side_panel.hide()
	var glyph_tray = get_node_or_null("GlyphTray")
	if glyph_tray:
		glyph_tray.hide()
	var piece_counter = get_node_or_null("PieceCounter")
	if piece_counter:
		piece_counter.hide()
	_ensure_player_docks()
	_ensure_key_bindings_panel()
	var drag_preview = get_node_or_null("DragPreview")
	if drag_preview:
		move_child(drag_preview, get_child_count() - 1)
	var handoff_screen = get_node_or_null("HandoffScreen")
	if handoff_screen:
		move_child(handoff_screen, get_child_count() - 1)
	var key_panel = get_node_or_null("KeyBindingsPanel")
	if key_panel:
		move_child(key_panel, get_child_count() - 1)

func _ensure_player_docks():
	var positions = _dock_positions_for_player_count()
	for i in range(4):
		var dock = get_node_or_null("PlayerDock" + str(i + 1))
		if not dock:
			dock = Control.new()
			dock.name = "PlayerDock" + str(i + 1)
			dock.set_script(PLAYER_DOCK_SCRIPT)
			add_child(dock)
		dock.setup(self, i, positions[i])

func _dock_positions_for_player_count() -> Array:
	if num_players == 2:
		return ["left", "right", "top", "bottom"]
	return ["left", "top", "right", "bottom"]

func _ensure_key_bindings_panel():
	var panel = get_node_or_null("KeyBindingsPanel")
	if not panel:
		panel = ColorRect.new()
		panel.name = "KeyBindingsPanel"
		panel.set_script(KEY_BINDINGS_PANEL_SCRIPT)
		add_child(panel)
		panel.hide()

func _make_panel_style(bg: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style

func _set_control_rect(control: Control, left: float, top: float, right: float, bottom: float):
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom

func _configure_layout():
	var viewport_size = get_viewport_rect().size
	if viewport_size.x <= 0 or viewport_size.y <= 0:
		return
	var two_player_side_layout = num_players == 2
	var margin = 20.0
	var gap = 14.0
	var side_width = clamp(viewport_size.x * 0.14, 190.0, 260.0)
	var dock_height = clamp(viewport_size.y * 0.16, 170.0, 210.0)
	var top_menu_height = clamp(viewport_size.y * 0.13, 126.0, 160.0)
	var max_board_width = viewport_size.x - (side_width * 2.0) - (gap * 2.0) - (margin * 2.0)
	var max_board_height = viewport_size.y - top_menu_height - gap - (margin * 2.0) if two_player_side_layout else viewport_size.y - (dock_height * 2.0) - (gap * 2.0) - (margin * 2.0)
	var cell_size = int(max(18.0, floor(min(max_board_width, max_board_height) / BOARD_SIZE)))
	var board_pixel_size = cell_size * BOARD_SIZE
	var board_x = floor((viewport_size.x - board_pixel_size) * 0.5)
	var board_y = floor(margin + top_menu_height + gap + max(0.0, viewport_size.y - (margin * 2.0) - top_menu_height - gap - board_pixel_size) * 0.5) if two_player_side_layout else floor((viewport_size.y - board_pixel_size) * 0.5)
	var left_x = board_x - gap - side_width
	var right_x = board_x + board_pixel_size + gap
	var top_y = board_y - gap - dock_height
	var bottom_y = board_y + board_pixel_size + gap

	var background = get_node_or_null("Background")
	if background:
		background.color = GAME_SETTINGS.get_background_color()
		_set_control_rect(background, 0.0, 0.0, viewport_size.x, viewport_size.y)

	var side_panel = get_node_or_null("SidePanel")
	if side_panel:
		side_panel.hide()

	var board_renderer = get_node_or_null("BoardRenderer")
	if board_renderer:
		board_renderer.cell_size = cell_size
		board_renderer.position = Vector2(board_x, board_y)
		board_renderer.queue_redraw()

	var piece_counter = get_node_or_null("PieceCounter")
	if piece_counter:
		piece_counter.hide()

	var turn_display = get_node_or_null("TurnDisplay")
	if turn_display:
		if two_player_side_layout:
			_set_control_rect(turn_display, margin, margin, viewport_size.x - margin, margin + top_menu_height)
		else:
			_set_control_rect(turn_display, left_x, top_y, board_x - gap, top_y + dock_height)
		turn_display.queue_redraw()

	var glyph_tray = get_node_or_null("GlyphTray")
	if glyph_tray:
		glyph_tray.hide()

	var dock_rects = []
	if two_player_side_layout:
		dock_rects = [
			Rect2(left_x, board_y, side_width, board_pixel_size),
			Rect2(right_x, board_y, side_width, board_pixel_size),
			Rect2(board_x, top_y, board_pixel_size, dock_height),
			Rect2(board_x, bottom_y, board_pixel_size, dock_height),
		]
	else:
		dock_rects = [
			Rect2(left_x, board_y, side_width, board_pixel_size),
			Rect2(board_x, top_y, board_pixel_size, dock_height),
			Rect2(right_x, board_y, side_width, board_pixel_size),
			Rect2(board_x, bottom_y, board_pixel_size, dock_height),
		]
	for i in range(4):
		var dock = get_node_or_null("PlayerDock" + str(i + 1))
		if dock:
			dock.visible = i < num_players
			var rect = dock_rects[i]
			_set_control_rect(dock, rect.position.x, rect.position.y, rect.end.x, rect.end.y)
			dock.queue_redraw()

	var handoff_screen = get_node_or_null("HandoffScreen")
	if handoff_screen:
		_set_control_rect(handoff_screen, 0.0, 0.0, viewport_size.x, viewport_size.y)

	var drag_preview = get_node_or_null("DragPreview")
	if drag_preview:
		_set_control_rect(drag_preview, 0.0, 0.0, viewport_size.x, viewport_size.y)

	var key_panel = get_node_or_null("KeyBindingsPanel")
	if key_panel:
		_set_control_rect(key_panel, 0.0, 0.0, viewport_size.x, viewport_size.y)

func _set_status_message(message: String):
	status_message = message
	status_message_changed.emit(message)

func _start_turn_timer():
	turn_started_msec = Time.get_ticks_msec()

func _commit_turn_time():
	if current_player < 0 or current_player >= player_move_time_ms.size():
		return
	var elapsed = max(0, Time.get_ticks_msec() - turn_started_msec)
	player_move_time_ms[current_player] += elapsed
	if match_timer_enabled and current_player < player_time_remaining_ms.size():
		player_time_remaining_ms[current_player] = max(0, player_time_remaining_ms[current_player] - elapsed)
		if player_time_remaining_ms[current_player] > 0:
			var increment_ms = int(_active_time_control().get("increment_seconds", 0)) * 1000
			player_time_remaining_ms[current_player] += increment_ms
	timers_updated.emit()

func reset_game():
	board.clear()
	for y in range(BOARD_SIZE):
		board.append([])
		for x in range(BOARD_SIZE):
			board[y].append(-1)
	current_player = 0
	turns_taken = 0
	game_over = false
	staged = false
	staged_cells.clear()
	last_placed_cells.clear()
	last_placed_player = -1
	player_has_placed_first = []
	player_out_of_moves = []
	player_glyph_trays = []
	player_move_time_ms = []
	player_placed_cells = []
	player_last_turn = []
	player_time_remaining_ms = []
	legal_hint_cells_cache = []
	legal_hint_cache_dirty = true
	match_end_reason = ""
	match_draw = false
	timed_out_player = -1
	is_bot_turn = false
	if match_time_control.is_empty():
		match_time_control = RANKED_RULES.time_control_for(num_players, match_ranked)
	var base_time_ms = int(_active_time_control().get("base_seconds", 0)) * 1000
	last_timer_ui_emit_msec = Time.get_ticks_msec()
	for p in range(num_players):
		player_has_placed_first.append(false)
		player_out_of_moves.append(false)
		player_move_time_ms.append(0)
		player_placed_cells.append(0)
		player_last_turn.append(999999)
		player_time_remaining_ms.append(base_time_ms if match_timer_enabled else 0)
		var tray = []
		for i in range(glyph_data.catalog.size()):
			tray.append(i)
		player_glyph_trays.append(tray)
	_set_status_message(get_player_name(current_player) + " starts.")
	_refresh_selected_glyph()
	_start_turn_timer()
	board_changed.emit()
	turn_changed.emit(current_player)

func _refresh_selected_glyph():
	var tray = player_glyph_trays[current_player]
	if tray.is_empty():
		selected_glyph_cells = []
		selected_glyph_index = -1
		selected_anchor_cell = Vector2i.ZERO
	else:
		selected_glyph_index = tray[0]
		selected_glyph_cells = glyph_data.get_glyph(selected_glyph_index)
		selected_anchor_cell = _choose_default_anchor(selected_glyph_cells)
		preview_position = _find_first_valid_origin(selected_glyph_cells)
	preview_valid = _validate_placement(selected_glyph_cells, preview_position)
	placement_preview_updated.emit(preview_position, preview_valid)

func _choose_default_anchor(glyph_cells: Array) -> Vector2i:
	if glyph_cells.is_empty():
		return Vector2i.ZERO
	var best = glyph_cells[0]
	var best_distance = abs(best.x) + abs(best.y)
	for cell in glyph_cells:
		var distance = abs(cell.x) + abs(cell.y)
		if distance < best_distance:
			best = cell
			best_distance = distance
	return best

func select_glyph_with_anchor(glyph_index: int, anchor_cell: Vector2i = Vector2i.ZERO):
	selected_glyph_index = glyph_index
	selected_glyph_cells = glyph_data.get_glyph(glyph_index)
	if _glyph_contains_cell(selected_glyph_cells, anchor_cell):
		selected_anchor_cell = anchor_cell
	else:
		selected_anchor_cell = _choose_default_anchor(selected_glyph_cells)
	staged = false
	staged_cells.clear()
	preview_valid = _validate_placement(selected_glyph_cells, preview_position)
	staged_updated.emit()
	placement_preview_updated.emit(preview_position, preview_valid)

func _glyph_contains_cell(glyph_cells: Array, target_cell: Vector2i) -> bool:
	for cell in glyph_cells:
		if cell == target_cell:
			return true
	return false

func _find_first_valid_origin(glyph_cells: Array) -> Vector2i:
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			var origin = Vector2i(x, y)
			if _validate_placement(glyph_cells, origin):
				return origin
	return preview_position

func select_next_glyph():
	var tray = player_glyph_trays[current_player]
	if tray.size() <= 1:
		return
	var current_idx = tray.find(selected_glyph_index)
	var next_idx = (current_idx + 1) % tray.size()
	selected_glyph_index = tray[next_idx]
	selected_glyph_cells = glyph_data.get_glyph(selected_glyph_index)
	selected_anchor_cell = _choose_default_anchor(selected_glyph_cells)
	staged = false
	staged_cells.clear()
	preview_valid = _validate_placement(selected_glyph_cells, preview_position)
	placement_preview_updated.emit(preview_position, preview_valid)

func select_prev_glyph():
	var tray = player_glyph_trays[current_player]
	if tray.size() <= 1:
		return
	var current_idx = tray.find(selected_glyph_index)
	var prev_idx = (current_idx - 1 + tray.size()) % tray.size()
	selected_glyph_index = tray[prev_idx]
	selected_glyph_cells = glyph_data.get_glyph(selected_glyph_index)
	selected_anchor_cell = _choose_default_anchor(selected_glyph_cells)
	staged = false
	staged_cells.clear()
	preview_valid = _validate_placement(selected_glyph_cells, preview_position)
	placement_preview_updated.emit(preview_position, preview_valid)

func rotate_selected_glyph():
	var anchor_board_cell = preview_position + selected_anchor_cell
	selected_glyph_cells = glyph_data.rotate(selected_glyph_cells)
	selected_anchor_cell = Vector2i(-selected_anchor_cell.y, selected_anchor_cell.x)
	preview_position = anchor_board_cell - selected_anchor_cell
	staged = false
	staged_cells.clear()
	preview_valid = _validate_placement(selected_glyph_cells, preview_position)
	placement_preview_updated.emit(preview_position, preview_valid)

func flip_selected_glyph():
	var anchor_board_cell = preview_position + selected_anchor_cell
	selected_glyph_cells = glyph_data.flip(selected_glyph_cells)
	selected_anchor_cell = Vector2i(-selected_anchor_cell.x, selected_anchor_cell.y)
	preview_position = anchor_board_cell - selected_anchor_cell
	staged = false
	staged_cells.clear()
	preview_valid = _validate_placement(selected_glyph_cells, preview_position)
	placement_preview_updated.emit(preview_position, preview_valid)

func move_preview(direction: Vector2i):
	var new_pos = preview_position + direction
	new_pos.x = clamp(new_pos.x, 0, BOARD_SIZE - 1)
	new_pos.y = clamp(new_pos.y, 0, BOARD_SIZE - 1)
	preview_position = new_pos
	staged = false
	staged_cells.clear()
	preview_valid = _validate_placement(selected_glyph_cells, preview_position)
	placement_preview_updated.emit(preview_position, preview_valid)

func set_preview_position(pos: Vector2i):
	preview_position = pos
	staged = false
	staged_cells.clear()
	preview_valid = _validate_placement(selected_glyph_cells, preview_position)
	placement_preview_updated.emit(preview_position, preview_valid)

func set_preview_anchor_position(board_cell: Vector2i):
	set_preview_position(board_cell - selected_anchor_cell)

func _is_in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < BOARD_SIZE and cell.y >= 0 and cell.y < BOARD_SIZE

func _get_gate_zone(player_index: int) -> Array:
	return [gate_corners[player_index]]

func _validate_placement(glyph_cells: Array, origin: Vector2i, player_index: int = -1) -> bool:
	if player_index == -1:
		player_index = current_player
	if _is_player_out_of_moves(player_index):
		return false
	if glyph_cells.is_empty():
		return false
	for cell in glyph_cells:
		var target = origin + cell
		if not _is_in_bounds(target):
			return false
	for cell in glyph_cells:
		var target = origin + cell
		if board[target.y][target.x] != -1:
			return false
	if player_index < 0 or player_index >= player_has_placed_first.size():
		return false
	if not player_has_placed_first[player_index]:
		return _validate_gate_placement(glyph_cells, origin, player_index)
	return _validate_anchor_placement(glyph_cells, origin, player_index)

func _validate_gate_placement(glyph_cells: Array, origin: Vector2i, player_index: int) -> bool:
	var gate_cell = gate_corners[player_index]
	for cell in glyph_cells:
		if (origin + cell) == gate_cell:
			return true
	return false

func _validate_anchor_placement(glyph_cells: Array, origin: Vector2i, player_index: int) -> bool:
	var has_corner_touch = false
	for cell in glyph_cells:
		var pos = origin + cell
		for dir in FLAT_DIRS:
			var neighbor = pos + dir
			if _is_in_bounds(neighbor) and board[neighbor.y][neighbor.x] == player_index:
				return false
		for dir in CORNER_DIRS:
			var neighbor = pos + dir
			if _is_in_bounds(neighbor) and board[neighbor.y][neighbor.x] == player_index:
				has_corner_touch = true
	return has_corner_touch

func stage_placement() -> bool:
	if _is_player_out_of_moves(current_player):
		_set_status_message(get_player_name(current_player) + " has no moves and is finished.")
		return false
	if not preview_valid:
		_set_status_message("That placement is blocked.")
		return false
	if selected_glyph_cells.is_empty():
		_set_status_message("Choose a piece first.")
		return false
	staged = true
	staged_cells = selected_glyph_cells.duplicate(true)
	staged_position = preview_position
	_set_status_message("Placement staged.")
	staged_updated.emit()
	placement_preview_updated.emit(preview_position, preview_valid)
	return true

func undo_stage():
	if not allows_stage_undo():
		_set_status_message("Stage clearing is disabled in human-vs-human matches.")
		return
	staged = false
	staged_cells.clear()
	_set_status_message("Staged placement cleared.")
	staged_updated.emit()
	placement_preview_updated.emit(preview_position, preview_valid)

func confirm_placement() -> bool:
	if _is_player_out_of_moves(current_player):
		_set_status_message(get_player_name(current_player) + " has no moves and is finished.")
		return false
	if not staged:
		_set_status_message("Stage a valid placement first.")
		return false
	if staged_cells.is_empty():
		_set_status_message("Choose a piece first.")
		return false
	var move_features = _placement_features(staged_cells, staged_position, current_player)
	_commit_turn_time()
	for cell in staged_cells:
		var target = staged_position + cell
		board[target.y][target.x] = current_player
	if current_player < player_placed_cells.size():
		player_placed_cells[current_player] += staged_cells.size()
	if current_player < player_last_turn.size():
		player_last_turn[current_player] = turns_taken
	player_has_placed_first[current_player] = true
	var tray = player_glyph_trays[current_player]
	var idx = tray.find(selected_glyph_index)
	if idx != -1:
		tray.remove_at(idx)
	turns_taken += 1
	last_placed_cells.clear()
	for cell in staged_cells:
		last_placed_cells.append(staged_position + cell)
	last_placed_player = current_player
	last_placed_updated.emit()
	staged = false
	staged_cells.clear()
	_mark_legal_hints_dirty()
	board_changed.emit()
	staged_updated.emit()
	if _should_train_from_player(current_player):
		AI_TRAINER.record_move(ai_trainer_profile_id, move_features)
	_next_turn()
	return true

func place_selected_piece() -> bool:
	if _is_player_out_of_moves(current_player):
		_set_status_message(get_player_name(current_player) + " has no moves and is finished.")
		return false
	if staged:
		return confirm_placement()
	if not preview_valid:
		_set_status_message("That placement is blocked.")
		return false
	if stage_placement():
		return confirm_placement()
	return false

func _next_turn():
	var checked_players = 0
	while checked_players < num_players:
		current_player = (current_player + 1) % num_players
		_mark_legal_hints_dirty()
		if _is_player_out_of_moves(current_player):
			checked_players += 1
			continue
		if _player_has_legal_move(current_player):
			break
		_mark_player_out_of_moves(current_player)
		_set_status_message(get_player_name(current_player) + " has no moves and is finished.")
		checked_players += 1
	if checked_players >= num_players:
		var winner = get_leading_player()
		_finish_match(winner, "no legal moves")
		return
	_refresh_selected_glyph()
	_start_turn_timer()
	turn_changed.emit(current_player)
	if current_player < bot_players.size() and bot_players[current_player]:
		is_bot_turn = true
		_set_status_message(get_player_name(current_player) + " bot is thinking.")
		call_deferred("execute_bot_turn")
	else:
		is_bot_turn = false
		_set_status_message(get_player_name(current_player) + " turn.")

func _finish_match(winner_index: int, reason: String):
	if game_over:
		return
	game_over = true
	is_bot_turn = false
	match_end_reason = reason
	match_draw = reason == "no legal moves"
	var reason_text = reason
	if reason == "ranked tie-break":
		reason_text = "ranked tie-break"
	elif reason == "no legal moves":
		reason_text = "no legal moves"
	elif reason == "timeout":
		reason_text = "timeout"
	if match_draw:
		_set_status_message("No legal moves remain. Match draw.")
	else:
		_set_status_message(get_player_name(winner_index) + " wins by " + reason_text + ".")
	game_finished.emit(winner_index)

func _finish_on_timeout(player_index: int):
	if game_over:
		return
	if player_index >= 0 and player_index < player_move_time_ms.size():
		var elapsed = max(0, Time.get_ticks_msec() - turn_started_msec)
		player_move_time_ms[player_index] += elapsed
	if player_index >= 0 and player_index < player_time_remaining_ms.size():
		player_time_remaining_ms[player_index] = 0
	timed_out_player = player_index
	var winner = _get_timeout_winner(player_index)
	_finish_match(winner, "timeout")

func _get_timeout_winner(player_index: int) -> int:
	if num_players <= 2:
		for p in range(num_players):
			if p != player_index:
				return p
	var rankings = get_ranked_results()
	for result in rankings:
		if int(result["player"]) != player_index:
			return int(result["player"])
	return 0

func _active_time_control() -> Dictionary:
	if match_time_control.is_empty():
		return RANKED_RULES.time_control_for(num_players, match_ranked)
	return match_time_control

func allows_stage_undo() -> bool:
	return _human_player_count() <= 1

func _human_player_count() -> int:
	var count = 0
	for i in range(num_players):
		if i >= bot_players.size() or not bot_players[i]:
			count += 1
	return count

func _is_player_out_of_moves(player_index: int) -> bool:
	if player_index < 0 or player_index >= player_out_of_moves.size():
		return false
	return bool(player_out_of_moves[player_index])

func _mark_player_out_of_moves(player_index: int):
	if player_index < 0 or player_index >= player_out_of_moves.size():
		return
	player_out_of_moves[player_index] = true
	if player_index == current_player:
		staged = false
		staged_cells.clear()
		selected_glyph_cells = []
		selected_glyph_index = -1
		preview_valid = false
		_mark_legal_hints_dirty()
		staged_updated.emit()
		placement_preview_updated.emit(preview_position, preview_valid)

func _player_has_legal_move(player_index: int) -> bool:
	if _is_player_out_of_moves(player_index):
		return false
	if player_index < 0 or player_index >= player_glyph_trays.size():
		return false
	return _find_valid_placement_for_player(player_index, true).size() > 0

func get_cell_owner(x: int, y: int) -> int:
	if x < 0 or x >= BOARD_SIZE or y < 0 or y >= BOARD_SIZE:
		return -1
	return board[y][x]

func get_player_name(player_index: int) -> String:
	if player_index >= 0 and player_index < PLAYER_NAMES.size():
		return PLAYER_NAMES[player_index]
	return "Player " + str(player_index + 1)

func get_remaining_piece_count(player_index: int) -> int:
	if player_index < 0 or player_index >= player_glyph_trays.size():
		return 0
	return player_glyph_trays[player_index].size()

func get_remaining_cell_count(player_index: int) -> int:
	if player_index < 0 or player_index >= player_glyph_trays.size():
		return 0
	var total = 0
	for glyph_index in player_glyph_trays[player_index]:
		total += glyph_data.get_glyph(glyph_index).size()
	return total

func get_leading_player() -> int:
	var rankings = get_ranked_results()
	if rankings.is_empty():
		return 0
	return rankings[0]["player"]

func get_ranked_results() -> Array:
	var results = []
	for player_index in range(num_players):
		results.append({
			"player": player_index,
			"remaining_cells": get_remaining_cell_count(player_index),
			"remaining_pieces": get_remaining_piece_count(player_index),
			"placed_cells": _get_player_placed_cells(player_index),
			"move_time_ms": _get_player_move_time_ms(player_index),
			"time_remaining_ms": get_player_time_remaining_ms(player_index),
			"last_turn": _get_player_last_turn(player_index),
		})
	results.sort_custom(func(a, b): return RANKED_RULES.sort_ranked_results(a, b))
	return results

func _get_player_placed_cells(player_index: int) -> int:
	if player_index < 0 or player_index >= player_placed_cells.size():
		return 0
	return player_placed_cells[player_index]

func _get_player_move_time_ms(player_index: int) -> int:
	if player_index < 0 or player_index >= player_move_time_ms.size():
		return 0
	var move_time = player_move_time_ms[player_index]
	if player_index == current_player and not game_over:
		move_time += max(0, Time.get_ticks_msec() - turn_started_msec)
	return move_time

func _get_player_last_turn(player_index: int) -> int:
	if player_index < 0 or player_index >= player_last_turn.size():
		return 999999
	return player_last_turn[player_index]

func get_player_time_remaining_ms(player_index: int) -> int:
	if not match_timer_enabled:
		return -1
	if player_index < 0 or player_index >= player_time_remaining_ms.size():
		return 0
	var remaining = player_time_remaining_ms[player_index]
	if player_index == current_player and not game_over:
		remaining -= max(0, Time.get_ticks_msec() - turn_started_msec)
	return max(0, remaining)

func get_player_clock_text(player_index: int) -> String:
	if match_timer_enabled:
		return "Clock " + format_time_ms(get_player_time_remaining_ms(player_index))
	return "Time " + format_time_ms(_get_player_move_time_ms(player_index))

func format_time_ms(milliseconds: int) -> String:
	var total_seconds = max(0, int(ceil(float(milliseconds) / 1000.0)))
	var minutes = int(total_seconds / 60)
	var seconds = total_seconds % 60
	var second_text = str(seconds)
	if seconds < 10:
		second_text = "0" + second_text
	return str(minutes) + ":" + second_text

func get_match_summary() -> String:
	var ranked_text = "Ranked" if match_ranked else "Casual"
	var timer_text = "No clock"
	if match_timer_enabled:
		timer_text = "Clock " + RANKED_RULES.describe_time_control(num_players, match_ranked)
	return match_mode_name + " | " + ranked_text + " | " + timer_text

func get_legal_hint_cells() -> Array:
	if not legal_hint_cache_dirty:
		return legal_hint_cells_cache
	if game_over or current_player < 0 or current_player >= num_players:
		legal_hint_cells_cache = []
		legal_hint_cache_dirty = false
		return legal_hint_cells_cache
	if not player_has_placed_first[current_player]:
		legal_hint_cells_cache = [gate_corners[current_player]]
		legal_hint_cache_dirty = false
		return legal_hint_cells_cache
	var hints = {}
	for y in range(BOARD_SIZE):
		for x in range(BOARD_SIZE):
			if board[y][x] != current_player:
				continue
			var own_cell = Vector2i(x, y)
			for dir in CORNER_DIRS:
				var hint = own_cell + dir
				if _is_in_bounds(hint) and board[hint.y][hint.x] == -1 and not _has_flat_neighbor_for_player(hint, current_player):
					hints[str(hint.x) + ":" + str(hint.y)] = hint
	var cells = []
	for key in hints.keys():
		cells.append(hints[key])
	legal_hint_cells_cache = cells
	legal_hint_cache_dirty = false
	return legal_hint_cells_cache

func _mark_legal_hints_dirty():
	legal_hint_cache_dirty = true

func _has_flat_neighbor_for_player(cell: Vector2i, player_index: int) -> bool:
	for dir in FLAT_DIRS:
		var neighbor = cell + dir
		if _is_in_bounds(neighbor) and board[neighbor.y][neighbor.x] == player_index:
			return true
	return false

func get_preview_cells() -> Array:
	if staged:
		var cells = []
		for offset in staged_cells:
			cells.append(staged_position + offset)
		return cells
	var cells = []
	for offset in selected_glyph_cells:
		cells.append(preview_position + offset)
	return cells

func has_preview_cells() -> bool:
	return not staged_cells.is_empty() if staged else not selected_glyph_cells.is_empty()

func get_all_valid_placements() -> Array:
	if _is_player_out_of_moves(current_player):
		return []
	return _find_valid_placement_for_player(current_player, false)

func _find_valid_placement_for_player(player_index: int, first_only: bool) -> Array:
	var results = []
	if _is_player_out_of_moves(player_index):
		return results
	if player_index < 0 or player_index >= player_glyph_trays.size():
		return results
	var tray = player_glyph_trays[player_index]
	for glyph_index in tray:
		for cells in glyph_data.get_variants(glyph_index):
			for y in range(BOARD_SIZE):
				for x in range(BOARD_SIZE):
					var origin = Vector2i(x, y)
					if _validate_placement(cells, origin, player_index):
						results.append({
							"glyph_index": glyph_index,
							"cells": cells,
							"origin": origin,
							"score": 0
						})
						if first_only:
							return results
	return results

func _placement_features(cells: Array, origin: Vector2i, player_index: int) -> Dictionary:
	var feature_size = float(cells.size())
	var blocks = 0.0
	var corner_links = 0.0
	var edge = 0.0
	var center = 0.0
	var space = 0.0
	var center_point = Vector2((BOARD_SIZE - 1) * 0.5, (BOARD_SIZE - 1) * 0.5)
	var max_center_distance = center_point.length()
	for cell in cells:
		var pos = origin + cell
		if pos.x == 0 or pos.y == 0 or pos.x == BOARD_SIZE - 1 or pos.y == BOARD_SIZE - 1:
			edge += 1.0
		var center_distance = Vector2(pos.x, pos.y).distance_to(center_point)
		center += 1.0 - clamp(center_distance / max_center_distance, 0.0, 1.0)
		for dir in FLAT_DIRS:
			var neighbor = pos + dir
			if _is_in_bounds(neighbor) and board[neighbor.y][neighbor.x] != -1 and board[neighbor.y][neighbor.x] != player_index:
				blocks += 1.0
		for dir in CORNER_DIRS:
			var neighbor = pos + dir
			if not _is_in_bounds(neighbor):
				continue
			if board[neighbor.y][neighbor.x] == player_index:
				corner_links += 1.0
			elif board[neighbor.y][neighbor.x] == -1 and not _has_flat_neighbor_for_player(neighbor, player_index):
				space += 1.0
	if feature_size <= 0.0:
		return {"size": 0.0, "blocks": 0.0, "corner_links": 0.0, "edge": 0.0, "center": 0.0, "space": 0.0}
	return {
		"size": feature_size,
		"blocks": blocks,
		"corner_links": corner_links,
		"edge": edge,
		"center": center / feature_size,
		"space": space,
	}

func _should_train_from_player(player_index: int) -> bool:
	if not ai_trainer_enabled:
		return false
	if player_index < 0 or player_index >= num_players:
		return false
	return player_index >= bot_players.size() or not bot_players[player_index]

func score_placement(placement: Dictionary, difficulty: int) -> int:
	var score = 0
	var cells = placement["cells"]
	var origin = placement["origin"]
	match difficulty:
		0:
			score = randi() % 100
		1:
			score = cells.size() * 10
		2:
			score = cells.size() * 10
			for cell in cells:
				var pos = origin + cell
				for dir in CORNER_DIRS:
					var neighbor = pos + dir
					if _is_in_bounds(neighbor) and board[neighbor.y][neighbor.x] != -1 and board[neighbor.y][neighbor.x] != current_player:
						score += 5
		3:
			score = cells.size() * 10
			for cell in cells:
				var pos = origin + cell
				for dir in CORNER_DIRS:
					var neighbor = pos + dir
					if _is_in_bounds(neighbor) and board[neighbor.y][neighbor.x] == -1:
						score += 3
				for dir in FLAT_DIRS:
					var neighbor = pos + dir
					if _is_in_bounds(neighbor) and board[neighbor.y][neighbor.x] == current_player:
						score -= 2
	if ai_trainer_enabled and current_player < bot_players.size() and bot_players[current_player]:
		var profile = AI_TRAINER.load_profile(ai_trainer_profile_id)
		var features = _placement_features(cells, origin, current_player)
		score += int(round(AI_TRAINER.score_style_fit(profile, features)))
		if ai_trainer_brutal:
			score += int(round(AI_TRAINER.score_brutal_fit(profile, features)))
	return score

func execute_bot_turn():
	if game_over:
		return
	var difficulty = 1
	if current_player < bot_difficulty.size():
		difficulty = bot_difficulty[current_player]
	var placements = get_all_valid_placements()
	if placements.is_empty():
		_set_status_message(get_player_name(current_player) + " has no moves.")
		_mark_player_out_of_moves(current_player)
		_next_turn()
		return
	for p in placements:
		p["score"] = score_placement(p, difficulty)
	placements.sort_custom(func(a, b): return a["score"] > b["score"])
	var pick
	if ai_trainer_enabled:
		var profile = AI_TRAINER.load_profile(ai_trainer_profile_id)
		var pick_window = AI_TRAINER.brutal_pick_window(placements.size()) if ai_trainer_brutal else AI_TRAINER.pick_window(profile, placements.size())
		pick = placements[randi() % pick_window]
		var trainer_label = "Brutal trainer" if ai_trainer_brutal else "Trainer bot"
		_set_status_message(trainer_label + " is thinking. " + AI_TRAINER.describe_profile(ai_trainer_profile_id).replace("\n", " | "))
	elif difficulty == 0:
		var top_count = max(1, placements.size() / 2)
		pick = placements[randi() % top_count]
	else:
		pick = placements[0]
	selected_glyph_index = pick["glyph_index"]
	selected_glyph_cells = pick["cells"]
	selected_anchor_cell = _choose_default_anchor(selected_glyph_cells)
	preview_position = pick["origin"]
	preview_valid = true
	staged = false
	staged_cells.clear()
	placement_preview_updated.emit(preview_position, preview_valid)
	await get_tree().create_timer(0.5).timeout
	if not is_inside_tree() or game_over:
		return
	stage_placement()
	staged_updated.emit()
	placement_preview_updated.emit(preview_position, preview_valid)
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree() or game_over:
		return
	confirm_placement()

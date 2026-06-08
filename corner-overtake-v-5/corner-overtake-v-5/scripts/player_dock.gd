extends Control

var GameSettings = preload("res://scripts/game_settings.gd")

const PADDING = 10
const HEADER_HEIGHT = 62
const GAP = 6
const CONTINUOUS_REDRAW_MS = 33

var game_state: Node
var player_index = 0
var dock_position = "left"
var dragging = false
var drag_glyph_index = -1
var hovered_glyph_index = -1
var state_anim_start_msec = 0
var last_continuous_redraw_msec = 0

func setup(state: Node, index: int, position_name: String):
	game_state = state
	player_index = index
	dock_position = position_name
	mouse_filter = Control.MOUSE_FILTER_STOP
	state_anim_start_msec = Time.get_ticks_msec()
	if not game_state.turn_changed.is_connected(_on_state_changed):
		game_state.turn_changed.connect(_on_state_changed)
	if not game_state.board_changed.is_connected(_on_state_changed):
		game_state.board_changed.connect(_on_state_changed)
	if not game_state.placement_preview_updated.is_connected(_on_preview_updated):
		game_state.placement_preview_updated.connect(_on_preview_updated)
	if game_state.has_signal("timers_updated") and not game_state.timers_updated.is_connected(_on_timers_updated):
		game_state.timers_updated.connect(_on_timers_updated)
	if not mouse_exited.is_connected(_on_mouse_exited):
		mouse_exited.connect(_on_mouse_exited)
	queue_redraw()

func _process(_delta):
	if not visible or not game_state or not _needs_continuous_redraw():
		return
	var now = Time.get_ticks_msec()
	if now - last_continuous_redraw_msec >= CONTINUOUS_REDRAW_MS:
		last_continuous_redraw_msec = now
		queue_redraw()

func _draw():
	if not game_state or player_index >= game_state.num_players:
		return
	var active = player_index == game_state.current_player and not game_state.game_over
	var color = game_state.player_colors[player_index]
	var pulse = _pulse(0.006)
	var bg = GameSettings.theme_color("panel_hover") if active else GameSettings.theme_color("panel")
	var border = color if active else GameSettings.theme_color("border_soft")
	if active:
		bg = bg.lightened(0.02 + pulse * 0.035)
		border = color.lightened(pulse * 0.22)
	draw_rect(Rect2(Vector2.ZERO, size), bg, true)
	draw_rect(Rect2(Vector2.ZERO, size), border, false, 2.0 + pulse if active else 1.0)
	if active:
		var accent = color
		accent.a = 0.16 + pulse * 0.12
		draw_rect(Rect2(0, 0, size.x, 5), accent, true)
	_draw_header(active, color)
	_draw_pieces(active, color)

func _draw_header(active: bool, color: Color):
	var title = "P" + str(player_index + 1) + " " + game_state.get_player_name(player_index)
	var remaining = str(game_state.get_remaining_piece_count(player_index)) + " pcs | " + str(game_state.get_remaining_cell_count(player_index)) + " cells"
	var clock_text = game_state.get_player_clock_text(player_index) if game_state.has_method("get_player_clock_text") else ""
	var title_color = GameSettings.theme_color("text")
	if active:
		title_color = color.darkened(0.18) if GameSettings.is_light_mode() else color.lightened(0.25)
	var font = get_theme_default_font()
	draw_string(font, Vector2(PADDING, 22), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, title_color)
	draw_string(font, Vector2(PADDING, 40), remaining, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GameSettings.theme_color("text_muted"))
	var clock_color = Color.html("#f6c64a") if active and game_state.match_timer_enabled else GameSettings.theme_color("text_subtle")
	draw_string(font, Vector2(PADDING, 57), clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, clock_color)
	if active:
		var pulse = _pulse(0.009)
		var center = Vector2(size.x - PADDING - 8, PADDING + 9)
		var ring = color
		ring.a = 0.18 + pulse * 0.16
		draw_circle(center, 11.0 + pulse * 3.0, ring)
		draw_circle(center, 6.0, color)
		if _is_bot_thinking(active):
			_draw_bot_thinking(center + Vector2(-30, 1), color)

func _draw_pieces(active: bool, color: Color):
	if player_index >= game_state.player_glyph_trays.size():
		return
	var tray = game_state.player_glyph_trays[player_index]
	var slot_size = _slot_size()
	var cell_size = _preview_cell_size(slot_size)
	for i in range(tray.size()):
		var glyph_index = tray[i]
		if dragging and glyph_index == drag_glyph_index:
			continue
		var slot = _slot_rect(i)
		var selected = active and glyph_index == game_state.selected_glyph_index
		var hovered = active and glyph_index == hovered_glyph_index
		var pulse = _pulse(0.008)
		var visual_slot = slot
		if selected:
			visual_slot = _expanded_rect(visual_slot, 2.0 + pulse * 1.5)
		elif hovered:
			visual_slot = _expanded_rect(visual_slot, 2.0)
			visual_slot.position.y -= 2.0
		var slot_bg = GameSettings.theme_color("slot_selected") if selected else GameSettings.theme_color("slot")
		if hovered and not selected:
			slot_bg = slot_bg.lightened(0.08)
		draw_rect(visual_slot, slot_bg, true)
		draw_rect(visual_slot, color if selected else GameSettings.theme_color("border_soft"), false, 2.0 if selected or hovered else 1.0)
		if selected:
			var glow = color
			glow.a = 0.16 + pulse * 0.18
			draw_rect(_expanded_rect(visual_slot, 3.0 + pulse * 2.0), glow, false, 2.0)
		_draw_glyph(game_state.glyph_data.get_glyph(glyph_index), visual_slot, cell_size, color)
		if selected:
			_draw_anchor_marker(game_state.glyph_data.get_glyph(glyph_index), visual_slot, cell_size, game_state.selected_anchor_cell)

func _draw_bot_thinking(origin: Vector2, color: Color):
	var now = Time.get_ticks_msec()
	for i in range(3):
		var phase = sin(float(now) * 0.012 + i * 0.95)
		var dot_color = color.lightened(0.18)
		dot_color.a = 0.34 + (phase + 1.0) * 0.22
		draw_circle(origin + Vector2(i * 8, 0), 2.5 + max(0.0, phase) * 1.5, dot_color)

func _draw_glyph(cells: Array, slot: Rect2, cell_size: int, color: Color):
	if cells.is_empty():
		return
	var min_x = cells[0].x
	var min_y = cells[0].y
	var max_x = cells[0].x
	var max_y = cells[0].y
	for cell in cells:
		min_x = min(min_x, cell.x)
		min_y = min(min_y, cell.y)
		max_x = max(max_x, cell.x)
		max_y = max(max_y, cell.y)
	var glyph_size = Vector2((max_x - min_x + 1) * cell_size, (max_y - min_y + 1) * cell_size)
	var origin = slot.position + (slot.size - glyph_size) * 0.5
	for cell in cells:
		var rect = Rect2(origin + Vector2((cell.x - min_x) * cell_size, (cell.y - min_y) * cell_size), Vector2(cell_size - 1, cell_size - 1))
		draw_rect(rect, color, true)
		draw_rect(rect, Color(1.0, 1.0, 1.0, 0.18), false, 1.0)

func _draw_anchor_marker(cells: Array, slot: Rect2, cell_size: int, anchor_cell: Vector2i):
	var rect = _cell_rect(cells, slot, cell_size, anchor_cell)
	if rect == null:
		return
	draw_circle(rect.position + rect.size * 0.5, max(2.0, cell_size * 0.28), Color.WHITE)
	draw_circle(rect.position + rect.size * 0.5, max(1.0, cell_size * 0.16), GameSettings.theme_color("anchor_dot"))

func _cell_rect(cells: Array, slot: Rect2, cell_size: int, target_cell: Vector2i):
	if cells.is_empty():
		return null
	var min_x = cells[0].x
	var min_y = cells[0].y
	var max_x = cells[0].x
	var max_y = cells[0].y
	for cell in cells:
		min_x = min(min_x, cell.x)
		min_y = min(min_y, cell.y)
		max_x = max(max_x, cell.x)
		max_y = max(max_y, cell.y)
	var glyph_size = Vector2((max_x - min_x + 1) * cell_size, (max_y - min_y + 1) * cell_size)
	var origin = slot.position + (slot.size - glyph_size) * 0.5
	for cell in cells:
		if cell == target_cell:
			return Rect2(origin + Vector2((cell.x - min_x) * cell_size, (cell.y - min_y) * cell_size), Vector2(cell_size - 1, cell_size - 1))
	return null

func _slot_size() -> int:
	if dock_position == "top" or dock_position == "bottom":
		return 46
	return 52

func _preview_cell_size(slot_size: int) -> int:
	return max(6, int(slot_size / 6))

func _columns() -> int:
	var slot_size = _slot_size()
	return max(1, int((size.x - PADDING * 2 + GAP) / (slot_size + GAP)))

func _slot_rect(index: int) -> Rect2:
	var slot_size = _slot_size()
	var col_count = _columns()
	var col = index % col_count
	var row = int(index / col_count)
	var x = PADDING + col * (slot_size + GAP)
	var y = HEADER_HEIGHT + PADDING + row * (slot_size + GAP)
	return Rect2(x, y, slot_size, slot_size)

func _glyph_at_position(pos: Vector2) -> int:
	if not game_state or player_index >= game_state.player_glyph_trays.size():
		return -1
	var tray = game_state.player_glyph_trays[player_index]
	for i in range(tray.size()):
		if _slot_rect(i).has_point(pos):
			return tray[i]
	return -1

func _glyph_hit_at_position(pos: Vector2) -> Dictionary:
	if not game_state or player_index >= game_state.player_glyph_trays.size():
		return {}
	var tray = game_state.player_glyph_trays[player_index]
	var slot_size = _slot_size()
	var cell_size = _preview_cell_size(slot_size)
	for i in range(tray.size()):
		var slot = _slot_rect(i)
		if not slot.has_point(pos):
			continue
		var glyph_index = tray[i]
		var cells = game_state.glyph_data.get_glyph(glyph_index)
		var anchor_cell = _cell_at_position(cells, slot, cell_size, pos)
		if anchor_cell == null:
			anchor_cell = game_state._choose_default_anchor(cells)
		return {
			"glyph_index": glyph_index,
			"anchor_cell": anchor_cell,
		}
	return {}

func _cell_at_position(cells: Array, slot: Rect2, cell_size: int, pos: Vector2):
	if cells.is_empty():
		return null
	var min_x = cells[0].x
	var min_y = cells[0].y
	var max_x = cells[0].x
	var max_y = cells[0].y
	for cell in cells:
		min_x = min(min_x, cell.x)
		min_y = min(min_y, cell.y)
		max_x = max(max_x, cell.x)
		max_y = max(max_y, cell.y)
	var glyph_size = Vector2((max_x - min_x + 1) * cell_size, (max_y - min_y + 1) * cell_size)
	var origin = slot.position + (slot.size - glyph_size) * 0.5
	for cell in cells:
		var rect = Rect2(origin + Vector2((cell.x - min_x) * cell_size, (cell.y - min_y) * cell_size), Vector2(cell_size - 1, cell_size - 1))
		if rect.has_point(pos):
			return cell
	return null

func _gui_input(event):
	if event is InputEventMouseMotion:
		var next_hover = _glyph_at_position(event.position) if _can_interact() else -1
		if next_hover != hovered_glyph_index:
			hovered_glyph_index = next_hover
			queue_redraw()
		return
	if not _can_interact():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			var hit = _glyph_hit_at_position(event.position)
			if not hit.is_empty():
				var glyph_index = hit["glyph_index"]
				var anchor_cell = hit["anchor_cell"]
				_select_glyph(glyph_index, anchor_cell)
				if event.double_click:
					game_state.place_selected_piece()
					get_viewport().set_input_as_handled()
					return
				dragging = true
				drag_glyph_index = glyph_index
				var drag_preview = game_state.get_node_or_null("DragPreview")
				if drag_preview:
					drag_preview.start_drag(glyph_index, anchor_cell)
				queue_redraw()
		elif dragging:
			dragging = false
			var drag_preview = game_state.get_node_or_null("DragPreview")
			if drag_preview:
				drag_preview.end_drag()
			_drop_on_board(event.position)
			drag_glyph_index = -1
			queue_redraw()

func _select_glyph(glyph_index: int, anchor_cell: Vector2i):
	game_state.select_glyph_with_anchor(glyph_index, anchor_cell)

func _drop_on_board(local_pointer_position: Vector2):
	var board_renderer = game_state.get_node_or_null("BoardRenderer")
	if not board_renderer:
		return
	if board_renderer.has_method("viewport_to_board"):
		var viewport_position = get_global_transform_with_canvas() * local_pointer_position
		var board_pos = board_renderer.viewport_to_board(viewport_position)
		if board_pos == null:
			return
		game_state.set_preview_anchor_position(board_pos)
		game_state.stage_placement()

func _can_interact() -> bool:
	if not game_state:
		return false
	if game_state.game_over or game_state.is_bot_turn:
		return false
	if player_index != game_state.current_player:
		return false
	if player_index < game_state.bot_players.size() and game_state.bot_players[player_index]:
		return false
	return true

func _on_state_changed(_player_index = 0):
	dragging = false
	drag_glyph_index = -1
	hovered_glyph_index = -1
	state_anim_start_msec = Time.get_ticks_msec()
	queue_redraw()

func _on_preview_updated(_position, _valid):
	queue_redraw()

func _on_timers_updated():
	if visible and game_state and player_index == game_state.current_player:
		queue_redraw()

func _on_mouse_exited():
	if hovered_glyph_index != -1:
		hovered_glyph_index = -1
		queue_redraw()

func _is_bot_thinking(active: bool) -> bool:
	return active and game_state.is_bot_turn and player_index < game_state.bot_players.size() and game_state.bot_players[player_index]

func _needs_continuous_redraw() -> bool:
	if player_index >= game_state.num_players:
		return false
	return player_index == game_state.current_player and not game_state.game_over

func _pulse(speed: float) -> float:
	return 0.5 + 0.5 * sin(float(Time.get_ticks_msec() - state_anim_start_msec) * speed)

func _expanded_rect(rect: Rect2, amount: float) -> Rect2:
	return Rect2(rect.position - Vector2(amount, amount), rect.size + Vector2(amount * 2.0, amount * 2.0))

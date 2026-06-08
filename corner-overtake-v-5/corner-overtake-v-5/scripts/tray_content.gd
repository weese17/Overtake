extends Control

var GameSettings = preload("res://scripts/game_settings.gd")

const PREVIEW_CELL_SIZE = 12
const TRAY_COLS = 3
const SLOT_SIZE = 74
const SLOT_GAP = 8

var game_state: Node
var drag_preview: Node
var dragging = false
var drag_glyph_index = -1

func _ready():
	mouse_filter = Control.MOUSE_FILTER_STOP
	var glyph_tray = get_parent().get_parent()
	game_state = glyph_tray.get_parent()
	drag_preview = game_state.get_node("DragPreview")
	game_state.turn_changed.connect(_on_turn_changed)
	game_state.board_changed.connect(_on_board_changed)
	game_state.placement_preview_updated.connect(_on_preview_updated)
	_update_content_size()
	queue_redraw()

func _draw():
	if not game_state or game_state.player_glyph_trays.is_empty():
		return
	var tray = game_state.player_glyph_trays[game_state.current_player]
	var glyph_data = game_state.glyph_data
	for i in range(tray.size()):
		var glyph_index = tray[i]
		if dragging and glyph_index == drag_glyph_index:
			continue
		var slot_rect = _get_slot_rect(i)
		var selected = glyph_index == game_state.selected_glyph_index
		var bg = GameSettings.theme_color("slot_selected") if selected else GameSettings.theme_color("slot")
		var border = game_state.player_colors[game_state.current_player] if selected else GameSettings.theme_color("border_soft")
		draw_rect(slot_rect, bg, true)
		draw_rect(slot_rect, border, false, 2.0 if selected else 1.0)
		_draw_glyph(glyph_data.get_glyph(glyph_index), slot_rect, game_state.player_colors[game_state.current_player])

func _draw_glyph(cells: Array, slot_rect: Rect2, color: Color):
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
	var glyph_width = (max_x - min_x + 1) * PREVIEW_CELL_SIZE
	var glyph_height = (max_y - min_y + 1) * PREVIEW_CELL_SIZE
	var origin = slot_rect.position + Vector2((slot_rect.size.x - glyph_width) * 0.5, (slot_rect.size.y - glyph_height) * 0.5)
	for cell in cells:
		var cell_pos = origin + Vector2((cell.x - min_x) * PREVIEW_CELL_SIZE, (cell.y - min_y) * PREVIEW_CELL_SIZE)
		var rect = Rect2(cell_pos, Vector2(PREVIEW_CELL_SIZE - 1, PREVIEW_CELL_SIZE - 1))
		draw_rect(rect, color, true)
		draw_rect(rect, Color(1.0, 1.0, 1.0, 0.18), false, 1.0)

func _get_slot_rect(index: int) -> Rect2:
	var col = index % TRAY_COLS
	var row = int(index / TRAY_COLS)
	var x = SLOT_GAP + col * (SLOT_SIZE + SLOT_GAP)
	var y = SLOT_GAP + row * (SLOT_SIZE + SLOT_GAP)
	return Rect2(x, y, SLOT_SIZE, SLOT_SIZE)

func _update_content_size():
	if not game_state or game_state.player_glyph_trays.is_empty():
		custom_minimum_size = Vector2(260, 1)
		return
	var tray = game_state.player_glyph_trays[game_state.current_player]
	var rows = int(ceil(float(tray.size()) / TRAY_COLS))
	custom_minimum_size = Vector2(TRAY_COLS * SLOT_SIZE + (TRAY_COLS + 1) * SLOT_GAP, rows * SLOT_SIZE + (rows + 1) * SLOT_GAP)

func _get_glyph_at_position(pos: Vector2) -> int:
	var tray = game_state.player_glyph_trays[game_state.current_player]
	for i in range(tray.size()):
		if _get_slot_rect(i).has_point(pos):
			return tray[i]
	return -1

func _gui_input(event):
	if game_state and (game_state.game_over or game_state.is_bot_turn):
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				var glyph_index = _get_glyph_at_position(event.position)
				if glyph_index != -1:
					dragging = true
					drag_glyph_index = glyph_index
					game_state.select_glyph_with_anchor(glyph_index, game_state._choose_default_anchor(game_state.glyph_data.get_glyph(glyph_index)))
					drag_preview.start_drag(glyph_index, game_state.selected_anchor_cell)
					queue_redraw()
			else:
				if dragging:
					dragging = false
					drag_preview.end_drag()
					var board_renderer = game_state.get_node_or_null("BoardRenderer")
					if board_renderer:
						if board_renderer.has_method("viewport_to_board"):
							var viewport_position = get_global_transform_with_canvas() * event.position
							var board_pos = board_renderer.viewport_to_board(viewport_position)
							if board_pos == null:
								drag_glyph_index = -1
								queue_redraw()
								return
							game_state.set_preview_anchor_position(board_pos)
							game_state.stage_placement()
					drag_glyph_index = -1
					queue_redraw()

func _on_turn_changed(_player_index: int):
	dragging = false
	drag_glyph_index = -1
	_update_content_size()
	queue_redraw()

func _on_board_changed():
	_update_content_size()
	queue_redraw()

func _on_preview_updated(_position, _valid):
	queue_redraw()

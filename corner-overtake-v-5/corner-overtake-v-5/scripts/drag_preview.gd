extends Control

var GameSettings = preload("res://scripts/game_settings.gd")

var game_state: Node
var dragging = false
var drag_glyph_index = -1
var drag_anchor_cell = Vector2i.ZERO
var drag_started_msec = 0

const PREVIEW_CELL_SIZE = 20

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_state = get_parent()
	hide()

func _process(_delta):
	if dragging:
		_snap_board_preview_to_mouse()
		queue_redraw()

func _draw():
	if not dragging or drag_glyph_index == -1 or not game_state:
		return
	var cells = game_state.selected_glyph_cells
	if cells.is_empty():
		cells = game_state.glyph_data.get_glyph(drag_glyph_index)
	if cells.is_empty():
		return
	var color = game_state.player_colors[game_state.current_player]
	var valid = game_state.preview_valid
	if not valid:
		color = Color.html("#ff665a")
	color.a = 0.78 if valid else 0.58
	var age = Time.get_ticks_msec() - drag_started_msec
	var pulse = 0.5 + 0.5 * sin(float(age) * 0.012)
	var visual_cell_size = PREVIEW_CELL_SIZE * (1.0 + pulse * 0.035)
	var mouse_pos = _local_pointer_position()
	var anchor = _resolved_anchor(cells)
	var origin = mouse_pos - Vector2(visual_cell_size * 0.5, visual_cell_size * 0.5)
	for cell in cells:
		var cell_x = origin.x + (cell.x - anchor.x) * visual_cell_size
		var cell_y = origin.y + (cell.y - anchor.y) * visual_cell_size
		var rect = Rect2(cell_x, cell_y, visual_cell_size - 1, visual_cell_size - 1)
		draw_rect(Rect2(rect.position + Vector2(3, 5), rect.size), Color(0.0, 0.0, 0.0, 0.24), true)
		draw_rect(rect, color, true)
		draw_rect(rect, Color(1.0, 1.0, 1.0, 0.35), false, 1.0)
		if cell == anchor:
			var center = rect.position + rect.size * 0.5
			draw_circle(center, 7.0 + pulse * 2.0, Color(1.0, 1.0, 1.0, 0.22))
			draw_circle(center, 4.5, Color.WHITE)
			draw_circle(center, 2.5, GameSettings.theme_color("anchor_dot"))

func start_drag(glyph_index: int, anchor_cell: Vector2i = Vector2i.ZERO):
	dragging = true
	drag_glyph_index = glyph_index
	drag_anchor_cell = anchor_cell
	drag_started_msec = Time.get_ticks_msec()
	show()

func end_drag() -> int:
	var idx = drag_glyph_index
	dragging = false
	drag_glyph_index = -1
	drag_anchor_cell = Vector2i.ZERO
	hide()
	queue_redraw()
	return idx

func _snap_board_preview_to_mouse():
	var board_renderer = game_state.get_node_or_null("BoardRenderer")
	if not board_renderer:
		return
	var anchor = _resolved_anchor(game_state.selected_glyph_cells)
	if board_renderer.has_method("get_board_cell_at_pointer"):
		var board_pos = board_renderer.get_board_cell_at_pointer()
		if board_pos == null:
			return
		var next_origin = board_pos - anchor
		if game_state.preview_position != next_origin:
			game_state.set_preview_anchor_position(board_pos)

func _local_pointer_position() -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * get_viewport().get_mouse_position()

func _resolved_anchor(cells: Array) -> Vector2i:
	if game_state and game_state._glyph_contains_cell(cells, drag_anchor_cell):
		return drag_anchor_cell
	if game_state:
		return game_state.selected_anchor_cell
	return Vector2i.ZERO

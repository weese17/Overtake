extends Node

var KeyBindings = preload("res://scripts/key_bindings.gd")
var game_state: Node

func _ready():
	game_state = get_parent()
	KeyBindings.ensure_actions()

func _input(event):
	if not game_state or game_state.game_over:
		return
	if _key_panel_is_open():
		return
	if game_state.is_bot_turn:
		return
	var handoff_screen = game_state.get_node_or_null("HandoffScreen")
	if handoff_screen and handoff_screen.visible:
		return
	if event is InputEventKey and event.echo:
		return

	if _action_pressed(event, "move_up"):
		game_state.move_preview(Vector2i(0, -1))
		get_viewport().set_input_as_handled()
	elif _action_pressed(event, "move_left"):
		game_state.move_preview(Vector2i(-1, 0))
		get_viewport().set_input_as_handled()
	elif _action_pressed(event, "move_down"):
		game_state.move_preview(Vector2i(0, 1))
		get_viewport().set_input_as_handled()
	elif _action_pressed(event, "move_right"):
		game_state.move_preview(Vector2i(1, 0))
		get_viewport().set_input_as_handled()
	elif _action_pressed(event, "rotate_piece"):
		game_state.rotate_selected_glyph()
		get_viewport().set_input_as_handled()
	elif _action_pressed(event, "flip_piece"):
		game_state.flip_selected_glyph()
		get_viewport().set_input_as_handled()
	elif _action_pressed(event, "next_piece"):
		game_state.select_next_glyph()
		get_viewport().set_input_as_handled()
	elif _action_pressed(event, "previous_piece"):
		game_state.select_prev_glyph()
		get_viewport().set_input_as_handled()
	elif _action_pressed(event, "place_piece_primary") or _action_pressed(event, "place_piece_secondary") or _action_pressed(event, "place_piece_mouse"):
		if event is InputEventMouseButton:
			_snap_preview_anchor_to_mouse(event)
		game_state.place_selected_piece()
		get_viewport().set_input_as_handled()
	elif _action_pressed(event, "undo_stage"):
		if game_state.has_method("undo_stage"):
			game_state.undo_stage()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.double_click:
			if _snap_preview_anchor_to_mouse(event):
				game_state.place_selected_piece()
				get_viewport().set_input_as_handled()
		else:
			_stage_from_board_click(event)

func _action_pressed(event: InputEvent, action_id: String) -> bool:
	return event.is_action_pressed(action_id, false, true)

func _stage_from_board_click(event: InputEvent = null):
	var board_pos = _board_cell_from_mouse_event(event)
	if board_pos != null:
		game_state.set_preview_anchor_position(board_pos)
		game_state.stage_placement()

func _snap_preview_anchor_to_mouse(event: InputEvent = null) -> bool:
	var board_pos = _board_cell_from_mouse_event(event)
	if board_pos != null:
		game_state.set_preview_anchor_position(board_pos)
		return true
	return false

func _board_cell_from_mouse_event(event: InputEvent = null):
	var board_renderer = game_state.get_node_or_null("BoardRenderer")
	if not board_renderer:
		return null
	if event is InputEventMouse and board_renderer.has_method("viewport_to_board"):
		var mouse_event = event as InputEventMouse
		return board_renderer.viewport_to_board(mouse_event.position)
	if board_renderer.has_method("get_board_cell_at_pointer"):
		return board_renderer.get_board_cell_at_pointer()
	return null

func _key_panel_is_open() -> bool:
	var panel = game_state.get_node_or_null("KeyBindingsPanel")
	return panel and panel.visible

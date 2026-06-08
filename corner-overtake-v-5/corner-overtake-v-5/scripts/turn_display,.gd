extends Control

var GameSettings = preload("res://scripts/game_settings.gd")

var game_state: Node
var title_label: Label
var status_label: Label
var rotate_btn: Button
var flip_btn: Button
var stage_btn: Button
var place_btn: Button
var undo_btn: Button
var menu_btn: Button
var keys_btn: Button
var button_row: GridContainer

func _ready():
	game_state = get_parent()
	mouse_filter = Control.MOUSE_FILTER_STOP
	for child in get_children():
		remove_child(child)
		child.free()
	_build_ui()
	game_state.turn_changed.connect(_on_turn_changed)
	game_state.game_finished.connect(_on_game_finished)
	game_state.staged_updated.connect(_refresh)
	game_state.placement_preview_updated.connect(_on_preview_updated)
	game_state.status_message_changed.connect(_on_status_message_changed)
	call_deferred("_refresh")

func _notification(what):
	if what == NOTIFICATION_RESIZED:
		_refresh_layout_mode()

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), GameSettings.theme_color("panel"), true)
	draw_rect(Rect2(Vector2.ZERO, size), GameSettings.theme_color("border"), false, 1.0)

func _build_ui():
	var margin = MarginContainer.new()
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	margin.add_child(stack)

	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 20)
	title_label.add_theme_color_override("font_color", GameSettings.theme_color("text"))
	title_label.text = "Ready"
	stack.add_child(title_label)

	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.add_theme_color_override("font_color", GameSettings.theme_color("text_muted"))
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(1, 36)
	stack.add_child(status_label)

	button_row = GridContainer.new()
	button_row.columns = 4
	button_row.add_theme_constant_override("h_separation", 7)
	button_row.add_theme_constant_override("v_separation", 7)
	button_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(button_row)

	rotate_btn = _make_action_button("Rotate")
	flip_btn = _make_action_button("Flip")
	stage_btn = _make_action_button("Stage")
	place_btn = _make_action_button("Place")
	undo_btn = _make_action_button("Clear")
	menu_btn = _make_action_button("Menu")
	keys_btn = _make_action_button("Keys")

	button_row.add_child(rotate_btn)
	button_row.add_child(flip_btn)
	button_row.add_child(stage_btn)
	button_row.add_child(place_btn)
	button_row.add_child(undo_btn)
	button_row.add_child(menu_btn)
	button_row.add_child(keys_btn)

	rotate_btn.pressed.connect(func(): _act("rotate"))
	flip_btn.pressed.connect(func(): _act("flip"))
	stage_btn.pressed.connect(func(): _act("stage"))
	place_btn.pressed.connect(func(): _act("place"))
	undo_btn.pressed.connect(func(): _act("undo"))
	menu_btn.pressed.connect(func(): _act("menu"))
	keys_btn.pressed.connect(func(): _act("keys"))
	_refresh_layout_mode()

func _refresh_layout_mode():
	if not button_row:
		return
	button_row.columns = 7 if size.x >= 650.0 else 4

func _make_action_button(text_value: String) -> Button:
	var button = Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(54, 34)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
	_style_button(button)
	return button

func _style_button(button: Button):
	var normal = StyleBoxFlat.new()
	normal.bg_color = GameSettings.theme_color("panel_soft")
	normal.border_color = GameSettings.theme_color("border_soft")
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.corner_radius_top_left = 6
	normal.corner_radius_top_right = 6
	normal.corner_radius_bottom_left = 6
	normal.corner_radius_bottom_right = 6
	var hover = normal.duplicate()
	hover.bg_color = GameSettings.theme_color("panel_hover")
	hover.border_color = Color.html("#f6c64a")
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_color_override("font_color", GameSettings.theme_color("button_text"))
	button.add_theme_color_override("font_hover_color", GameSettings.theme_color("button_hover_text"))
	button.add_theme_color_override("font_pressed_color", GameSettings.theme_color("button_hover_text"))
	button.add_theme_color_override("font_disabled_color", GameSettings.theme_color("disabled_text"))

func _act(action: String):
	if action == "menu":
		get_tree().change_scene_to_file("res://Menu.tscn")
		return
	if action == "keys":
		var panel = game_state.get_node_or_null("KeyBindingsPanel")
		if panel and panel.has_method("show_panel"):
			panel.show_panel()
		return
	if not game_state or game_state.game_over or game_state.is_bot_turn:
		return
	match action:
		"rotate":
			game_state.rotate_selected_glyph()
		"flip":
			game_state.flip_selected_glyph()
		"stage":
			game_state.stage_placement()
		"place":
			game_state.place_selected_piece()
		"undo":
			game_state.undo_stage()
	_refresh()

func _refresh():
	if not game_state:
		return
	var player_index = game_state.current_player
	var player_name = game_state.get_player_name(player_index)
	if game_state.game_over:
		title_label.text = "Game Over"
	else:
		title_label.text = "Player " + str(player_index + 1) + " - " + player_name
	status_label.text = game_state.status_message
	title_label.add_theme_color_override("font_color", GameSettings.theme_color("text"))
	status_label.add_theme_color_override("font_color", GameSettings.theme_color("text_muted"))
	for button in [rotate_btn, flip_btn, stage_btn, place_btn, undo_btn, menu_btn, keys_btn]:
		if button:
			_style_button(button)
	var locked = game_state.game_over or game_state.is_bot_turn
	rotate_btn.disabled = locked
	flip_btn.disabled = locked
	stage_btn.disabled = locked or not game_state.preview_valid or game_state.staged
	place_btn.disabled = locked or (not game_state.staged and not game_state.preview_valid)
	undo_btn.disabled = locked or not game_state.staged or (game_state.has_method("allows_stage_undo") and not game_state.allows_stage_undo())
	menu_btn.disabled = false
	keys_btn.disabled = false
	queue_redraw()

func _on_turn_changed(_player_index: int):
	_refresh()

func _on_game_finished(winner_index: int):
	title_label.text = "Game Over"
	if bool(game_state.get("match_draw")):
		status_label.text = "Match draw."
	else:
		status_label.text = game_state.get_player_name(winner_index) + " wins."
	_refresh()

func _on_preview_updated(_position, _valid):
	_refresh()

func _on_status_message_changed(_message: String):
	_refresh()

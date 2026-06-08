extends ColorRect

var GameSettings = preload("res://scripts/game_settings.gd")

var label: Label
var summary_label: Label
var results_label: Label
var menu_btn: Button
var rematch_btn: Button
var panel: PanelContainer
var game_state: Node
var intro_tween: Tween
var shown_msec = 0

func _ready():
	game_state = get_parent()
	color = GameSettings.theme_color("overlay")
	mouse_filter = Control.MOUSE_FILTER_STOP
	for child in get_children():
		remove_child(child)
		child.free()
	_build_ui()
	game_state.turn_changed.connect(_on_turn_changed)
	game_state.game_finished.connect(_on_game_finished)
	menu_btn.pressed.connect(_on_menu_pressed)
	rematch_btn.pressed.connect(_on_rematch_pressed)
	hide()

func _process(_delta):
	if visible and label:
		var pulse = 0.5 + 0.5 * sin(float(Time.get_ticks_msec() - shown_msec) * 0.004)
		var title_color = GameSettings.theme_color("text")
		if GameSettings.is_light_mode():
			title_color = title_color.darkened(pulse * 0.10)
		else:
			title_color = title_color.lightened(pulse * 0.08)
		label.add_theme_color_override("font_color", title_color)

func _build_ui():
	var center = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	add_child(center)

	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 620)
	panel.pivot_offset = panel.custom_minimum_size * 0.5
	panel.add_theme_stylebox_override("panel", _make_panel_style(GameSettings.theme_color("panel"), GameSettings.theme_color("border"), 2, 8))
	center.add_child(panel)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)

	var stack = VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 12)
	margin.add_child(stack)

	label = Label.new()
	label.add_theme_font_size_override("font_size", 32)
	label.add_theme_color_override("font_color", GameSettings.theme_color("text"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(1, 76)
	stack.add_child(label)

	summary_label = Label.new()
	summary_label.add_theme_font_size_override("font_size", 17)
	summary_label.add_theme_color_override("font_color", GameSettings.theme_color("text_muted"))
	summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_label.custom_minimum_size = Vector2(1, 54)
	stack.add_child(summary_label)

	results_label = Label.new()
	results_label.add_theme_font_size_override("font_size", 17)
	results_label.add_theme_color_override("font_color", GameSettings.theme_color("text"))
	results_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	results_label.custom_minimum_size = Vector2(680, 300)
	stack.add_child(results_label)

	var button_row = HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 14)
	stack.add_child(button_row)

	rematch_btn = _make_button("Rematch")
	button_row.add_child(rematch_btn)

	menu_btn = _make_button("Menu")
	button_row.add_child(menu_btn)

func _make_button(text_value: String) -> Button:
	var new_button = Button.new()
	new_button.text = text_value
	new_button.custom_minimum_size = Vector2(220, 56)
	new_button.add_theme_font_size_override("font_size", 20)
	var normal = _make_panel_style(GameSettings.theme_color("panel_soft"), GameSettings.theme_color("border_soft"), 1, 7)
	var hover = _make_panel_style(GameSettings.theme_color("panel_hover"), Color.html("#f6c64a"), 2, 7)
	new_button.add_theme_stylebox_override("normal", normal)
	new_button.add_theme_stylebox_override("hover", hover)
	new_button.add_theme_stylebox_override("pressed", hover)
	new_button.add_theme_color_override("font_color", GameSettings.theme_color("button_text"))
	new_button.add_theme_color_override("font_hover_color", GameSettings.theme_color("button_hover_text"))
	new_button.add_theme_color_override("font_pressed_color", GameSettings.theme_color("button_hover_text"))
	return new_button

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

func _on_turn_changed(_player_index: int):
	hide()

func _on_game_finished(winner_index: int):
	_apply_theme()
	if bool(game_state.get("match_draw")):
		label.text = "Match Draw"
	else:
		var winner_name = "Player " + str(winner_index + 1) + " - " + game_state.get_player_name(winner_index)
		label.text = winner_name + "\nWins"
	summary_label.text = game_state.status_message + "\n" + game_state.get_match_summary()
	results_label.text = _build_results_text(winner_index)
	menu_btn.show()
	rematch_btn.show()
	shown_msec = Time.get_ticks_msec()
	if is_instance_valid(intro_tween):
		intro_tween.kill()
	modulate = Color(1, 1, 1, 0)
	panel.modulate = Color(1, 1, 1, 0)
	panel.scale = Vector2(0.92, 0.92)
	show()
	intro_tween = create_tween()
	intro_tween.set_parallel(true)
	intro_tween.tween_property(self, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro_tween.tween_property(panel, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro_tween.tween_property(panel, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _apply_theme():
	color = GameSettings.theme_color("overlay")
	if panel:
		panel.add_theme_stylebox_override("panel", _make_panel_style(GameSettings.theme_color("panel"), GameSettings.theme_color("border"), 2, 8))
	if label:
		label.add_theme_color_override("font_color", GameSettings.theme_color("text"))
	if summary_label:
		summary_label.add_theme_color_override("font_color", GameSettings.theme_color("text_muted"))
	if results_label:
		results_label.add_theme_color_override("font_color", GameSettings.theme_color("text"))
	for button in [menu_btn, rematch_btn]:
		if button:
			var normal = _make_panel_style(GameSettings.theme_color("panel_soft"), GameSettings.theme_color("border_soft"), 1, 7)
			var hover = _make_panel_style(GameSettings.theme_color("panel_hover"), Color.html("#f6c64a"), 2, 7)
			button.add_theme_stylebox_override("normal", normal)
			button.add_theme_stylebox_override("hover", hover)
			button.add_theme_stylebox_override("pressed", hover)
			button.add_theme_color_override("font_color", GameSettings.theme_color("button_text"))
			button.add_theme_color_override("font_hover_color", GameSettings.theme_color("button_hover_text"))
			button.add_theme_color_override("font_pressed_color", GameSettings.theme_color("button_hover_text"))

func _build_results_text(winner_index: int) -> String:
	var text = ""
	var rankings = game_state.get_ranked_results()
	for i in range(rankings.size()):
		var result = rankings[i]
		var player = int(result["player"])
		var line = str(i + 1) + ". P" + str(player + 1) + " " + game_state.get_player_name(player)
		if bool(game_state.get("match_draw")) and i == 0:
			line += " - Top score"
		elif player == winner_index:
			line += " - Winner"
		if player == game_state.timed_out_player:
			line += " - Timed out"
		line += "\n"
		line += "   Remaining: " + str(result["remaining_cells"]) + " cells, " + str(result["remaining_pieces"]) + " pieces"
		line += " | Placed: " + str(result["placed_cells"])
		line += " | Move time: " + game_state.format_time_ms(int(result["move_time_ms"]))
		if game_state.match_timer_enabled:
			line += " | Clock: " + game_state.format_time_ms(int(result["time_remaining_ms"]))
		text += line + "\n"
	return text

func _on_rematch_pressed():
	hide()
	if game_state:
		game_state.reset_game()

func _on_menu_pressed():
	get_tree().change_scene_to_file("res://Menu.tscn")

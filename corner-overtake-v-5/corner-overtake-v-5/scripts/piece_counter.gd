extends Control

var game_state: Node
var player_rows = []

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_state = get_parent()
	for child in get_children():
		remove_child(child)
		child.free()
	_build_ui()
	game_state.turn_changed.connect(_on_state_changed)
	game_state.board_changed.connect(_on_state_changed)
	call_deferred("_update_rows")

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color.html("#222733"), true)
	draw_rect(Rect2(Vector2.ZERO, size), Color.html("#445066"), false, 1.0)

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
	stack.add_theme_constant_override("separation", 6)
	margin.add_child(stack)

	for player_index in range(4):
		var row = HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.custom_minimum_size = Vector2(1, 22)
		stack.add_child(row)

		var swatch = ColorRect.new()
		swatch.custom_minimum_size = Vector2(16, 16)
		row.add_child(swatch)

		var name_label = Label.new()
		name_label.add_theme_font_size_override("font_size", 15)
		name_label.add_theme_color_override("font_color", Color.html("#f6f3ec"))
		name_label.custom_minimum_size = Vector2(96, 1)
		row.add_child(name_label)

		var count_label = Label.new()
		count_label.add_theme_font_size_override("font_size", 14)
		count_label.add_theme_color_override("font_color", Color.html("#bac1cf"))
		count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(count_label)

		player_rows.append({
			"row": row,
			"swatch": swatch,
			"name": name_label,
			"count": count_label,
		})

func _update_rows():
	if not game_state or game_state.player_glyph_trays.is_empty():
		return
	for player_index in range(player_rows.size()):
		var row_data = player_rows[player_index]
		var row = row_data["row"]
		row.visible = player_index < game_state.num_players
		if not row.visible:
			continue
		var player_color = game_state.player_colors[player_index]
		row_data["swatch"].color = player_color
		row_data["name"].text = "P" + str(player_index + 1) + " " + game_state.get_player_name(player_index)
		row_data["count"].text = str(game_state.get_remaining_piece_count(player_index)) + " pcs | " + str(game_state.get_remaining_cell_count(player_index)) + " cells"
		var active = player_index == game_state.current_player and not game_state.game_over
		row_data["name"].add_theme_color_override("font_color", player_color.lightened(0.2) if active else Color.html("#f6f3ec"))
		row_data["count"].add_theme_color_override("font_color", Color.html("#f6c64a") if active else Color.html("#bac1cf"))
	queue_redraw()

func _on_state_changed(_player_index = 0):
	_update_rows()

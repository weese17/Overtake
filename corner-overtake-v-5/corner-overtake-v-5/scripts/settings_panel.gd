extends ColorRect

var KeyBindings = preload("res://scripts/key_bindings.gd")
var GameSettings = preload("res://scripts/game_settings.gd")

var binding_rows = {}
var pending_action = ""
var prompt_label: Label
var ratio_select: OptionButton
var theme_select: OptionButton
var profile_private_toggle: CheckButton
var ai_enabled_toggle: CheckButton
var ai_auto_upload_toggle: CheckButton
var apply_btn: Button
var settings_status_label: Label
var content_panel: PanelContainer
var panel_tween: Tween
var color_selects: Array[OptionButton] = []
var color_picker_buttons: Array[ColorPickerButton] = []
var color_swatch_frames: Array[PanelContainer] = []
var color_swatches: Array[ColorRect] = []
var pending_ratio_id = ""
var pending_theme_id = "black"
var pending_profile_private = true
var pending_ai_enabled = true
var pending_ai_auto_upload = false
var pending_colors: Array = []
var pending_binding_specs: Dictionary = {}
var settings_dirty = false
var suppress_setting_changes = false

func _ready():
	color = GameSettings.theme_color("overlay")
	mouse_filter = Control.MOUSE_FILTER_STOP
	KeyBindings.ensure_actions()
	GameSettings.apply_saved_screen_ratio()
	_build_ui()
	hide()

func _input(event):
	if not visible:
		return
	if pending_action.is_empty():
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_hide_panel()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			pending_action = ""
			_refresh()
			get_viewport().set_input_as_handled()
			return
		pending_binding_specs[pending_action] = KeyBindings.event_to_spec(event)
		pending_action = ""
		_refresh_apply_state()
		_refresh()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		pending_binding_specs[pending_action] = KeyBindings.event_to_spec(event)
		pending_action = ""
		_refresh_apply_state()
		_refresh()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		pending_binding_specs[pending_action] = KeyBindings.event_to_spec(event)
		pending_action = ""
		_refresh_apply_state()
		_refresh()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion and abs(event.axis_value) >= 0.55:
		pending_binding_specs[pending_action] = KeyBindings.event_to_spec(event)
		pending_action = ""
		_refresh_apply_state()
		_refresh()
		get_viewport().set_input_as_handled()

func show_panel():
	show()
	pending_action = ""
	_load_pending_settings()
	_sync_setting_controls()
	_apply_theme()
	_animate_open()
	_refresh()

func _build_ui():
	_load_pending_settings()

	var center = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	add_child(center)

	content_panel = PanelContainer.new()
	content_panel.custom_minimum_size = Vector2(760, 760)
	center.add_child(content_panel)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	content_panel.add_child(margin)

	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	margin.add_child(stack)

	var title = Label.new()
	title.text = "Settings"
	title.add_theme_font_size_override("font_size", 32)
	_register_label(title, "text")
	stack.add_child(title)

	_add_screen_ratio_section(stack)
	_add_theme_section(stack)
	_add_profile_section(stack)
	_add_ai_section(stack)
	_add_player_color_section(stack)
	_add_keybinding_section(stack)

	settings_status_label = Label.new()
	settings_status_label.add_theme_font_size_override("font_size", 13)
	_register_label(settings_status_label, "text_muted")
	stack.add_child(settings_status_label)

	var footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	stack.add_child(footer)

	apply_btn = _make_footer_button("Apply")
	var reset_colors_btn = _make_footer_button("Reset Colors")
	var reset_keys_btn = _make_footer_button("Reset Keys")
	var close_btn = _make_footer_button("Close")
	footer.add_child(apply_btn)
	footer.add_child(reset_colors_btn)
	footer.add_child(reset_keys_btn)
	footer.add_child(close_btn)
	apply_btn.pressed.connect(_apply_settings)
	reset_colors_btn.pressed.connect(_reset_colors)
	reset_keys_btn.pressed.connect(_reset_keys)
	close_btn.pressed.connect(_hide_panel)
	_apply_theme()
	_refresh_apply_state()

func _add_screen_ratio_section(parent: VBoxContainer):
	var label = _make_section_label("Screen Ratio")
	parent.add_child(label)

	ratio_select = OptionButton.new()
	ratio_select.custom_minimum_size = Vector2(240, 42)
	for ratio in GameSettings.SCREEN_RATIOS:
		ratio_select.add_item(ratio["label"])
	var selected_id = pending_ratio_id
	for i in range(GameSettings.SCREEN_RATIOS.size()):
		if GameSettings.SCREEN_RATIOS[i]["id"] == selected_id:
			ratio_select.select(i)
			break
	ratio_select.item_selected.connect(_on_ratio_selected)
	_register_button(ratio_select)
	parent.add_child(ratio_select)

func _add_theme_section(parent: VBoxContainer):
	var label = _make_section_label("Background")
	parent.add_child(label)

	theme_select = OptionButton.new()
	theme_select.custom_minimum_size = Vector2(240, 42)
	for theme in GameSettings.THEME_MODES:
		theme_select.add_item(theme["label"])
	for i in range(GameSettings.THEME_MODES.size()):
		if GameSettings.THEME_MODES[i]["id"] == pending_theme_id:
			theme_select.select(i)
			break
	theme_select.item_selected.connect(_on_theme_selected)
	_register_button(theme_select)
	parent.add_child(theme_select)

func _add_profile_section(parent: VBoxContainer):
	var label = _make_section_label("Profile")
	parent.add_child(label)

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)

	profile_private_toggle = _make_setting_toggle("Make Profile Private")
	profile_private_toggle.button_pressed = pending_profile_private
	profile_private_toggle.toggled.connect(_on_profile_private_toggled)
	row.add_child(profile_private_toggle)

func _add_ai_section(parent: VBoxContainer):
	var label = _make_section_label("AI")
	parent.add_child(label)

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)

	ai_enabled_toggle = _make_setting_toggle("Allow AI")
	ai_enabled_toggle.button_pressed = pending_ai_enabled
	ai_enabled_toggle.toggled.connect(_on_ai_enabled_toggled)
	row.add_child(ai_enabled_toggle)

	ai_auto_upload_toggle = _make_setting_toggle("Auto Upload")
	ai_auto_upload_toggle.button_pressed = pending_ai_auto_upload
	ai_auto_upload_toggle.disabled = not pending_ai_enabled
	ai_auto_upload_toggle.toggled.connect(_on_ai_auto_upload_toggled)
	row.add_child(ai_auto_upload_toggle)

func _add_player_color_section(parent: VBoxContainer):
	var label = _make_section_label("Player Colors")
	parent.add_child(label)

	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)

	var colors = pending_colors
	for i in range(4):
		var column = VBoxContainer.new()
		column.add_theme_constant_override("separation", 5)
		row.add_child(column)

		var player_label = Label.new()
		player_label.text = "P" + str(i + 1)
		player_label.add_theme_font_size_override("font_size", 18)
		_register_label(player_label, "text")
		column.add_child(player_label)

		var select = OptionButton.new()
		select.custom_minimum_size = Vector2(130, 38)
		for preset in GameSettings.COLOR_PRESETS:
			select.add_item(preset["name"])
		select.select(GameSettings.closest_color_preset_index(colors[i]))
		select.item_selected.connect(_on_player_color_selected.bind(i))
		_register_button(select)
		column.add_child(select)
		color_selects.append(select)

		var color_picker = ColorPickerButton.new()
		color_picker.text = "Color Wheel"
		color_picker.custom_minimum_size = Vector2(130, 38)
		color_picker.color = colors[i]
		color_picker.edit_alpha = false
		color_picker.color_changed.connect(_on_player_custom_color_changed.bind(i))
		color_picker.set_meta("theme_color_picker", true)
		color_picker.set_meta("player_index", i)
		_apply_color_picker_theme(color_picker)
		column.add_child(color_picker)
		color_picker_buttons.append(color_picker)

		var swatch_frame = PanelContainer.new()
		swatch_frame.custom_minimum_size = Vector2(130, 26)
		swatch_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_apply_color_swatch_frame_theme(swatch_frame)
		column.add_child(swatch_frame)
		color_swatch_frames.append(swatch_frame)

		var swatch_margin = MarginContainer.new()
		swatch_margin.add_theme_constant_override("margin_left", 3)
		swatch_margin.add_theme_constant_override("margin_top", 3)
		swatch_margin.add_theme_constant_override("margin_right", 3)
		swatch_margin.add_theme_constant_override("margin_bottom", 3)
		swatch_frame.add_child(swatch_margin)

		var swatch = ColorRect.new()
		swatch.custom_minimum_size = Vector2(1, 20)
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.color = colors[i]
		swatch_margin.add_child(swatch)
		color_swatches.append(swatch)

func _add_keybinding_section(parent: VBoxContainer):
	var label = _make_section_label("Key Bindings")
	parent.add_child(label)

	prompt_label = Label.new()
	prompt_label.text = "Select a binding, then press a key, mouse button, or controller input."
	prompt_label.add_theme_font_size_override("font_size", 14)
	_register_label(prompt_label, "text_muted")
	parent.add_child(prompt_label)

	var list = GridContainer.new()
	list.columns = 4
	list.add_theme_constant_override("h_separation", 10)
	list.add_theme_constant_override("v_separation", 8)
	parent.add_child(list)

	for action in KeyBindings.get_actions():
		var action_label = Label.new()
		action_label.text = action["label"]
		action_label.custom_minimum_size = Vector2(150, 34)
		action_label.add_theme_font_size_override("font_size", 14)
		_register_label(action_label, "text")
		list.add_child(action_label)

		var button = Button.new()
		button.custom_minimum_size = Vector2(150, 34)
		button.add_theme_font_size_override("font_size", 13)
		if bool(action.get("editable", true)):
			button.pressed.connect(_start_capture.bind(action["id"]))
		else:
			button.disabled = true
		_register_button(button)
		list.add_child(button)
		binding_rows[action["id"]] = button

func _make_section_label(text_value: String) -> Label:
	var label = Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", 20)
	_register_label(label, "text")
	return label

func _make_footer_button(text_value: String) -> Button:
	var button = Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(132, 42)
	button.add_theme_font_size_override("font_size", 15)
	_register_button(button)
	return button

func _make_setting_toggle(text_value: String) -> CheckButton:
	var toggle = CheckButton.new()
	toggle.text = text_value
	toggle.custom_minimum_size = Vector2(180, 40)
	toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	toggle.add_theme_font_size_override("font_size", 15)
	_register_button(toggle)
	return toggle

func _make_style(bg: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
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

func _register_label(label: Label, role: String):
	label.set_meta("theme_text_role", role)
	_apply_label_theme(label)

func _register_button(button: Button):
	button.set_meta("theme_button", true)
	_apply_button_theme(button)

func _apply_theme():
	color = GameSettings.theme_color("overlay")
	if content_panel:
		content_panel.add_theme_stylebox_override("panel", _make_style(GameSettings.theme_color("panel"), GameSettings.theme_color("border"), 2, 8))
	for frame in color_swatch_frames:
		_apply_color_swatch_frame_theme(frame)
	_apply_theme_recursive(self)

func _apply_theme_recursive(node: Node):
	if node is ColorPickerButton and node.has_meta("theme_color_picker"):
		_apply_color_picker_theme(node as ColorPickerButton)
	elif node is Label and node.has_meta("theme_text_role"):
		_apply_label_theme(node as Label)
	elif node is Button and node.has_meta("theme_button"):
		_apply_button_theme(node as Button)
	for child in node.get_children():
		_apply_theme_recursive(child)

func _apply_label_theme(label: Label):
	label.add_theme_color_override("font_color", GameSettings.theme_color(str(label.get_meta("theme_text_role", "text"))))

func _apply_button_theme(button: Button):
	var normal = _make_style(GameSettings.theme_color("panel_soft"), GameSettings.theme_color("border_soft"), 1, 7)
	var hover = _make_style(GameSettings.theme_color("panel_hover"), Color.html("#4cc9f0"), 2, 7)
	var pressed = _make_style(GameSettings.theme_color("panel_selected"), Color.html("#4cc9f0"), 2, 7)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", pressed)
	button.add_theme_color_override("font_color", GameSettings.theme_color("button_text"))
	button.add_theme_color_override("font_hover_color", GameSettings.theme_color("button_hover_text"))
	button.add_theme_color_override("font_pressed_color", GameSettings.theme_color("button_hover_text"))
	button.add_theme_color_override("font_disabled_color", GameSettings.theme_color("disabled_text"))

func _apply_color_picker_theme(button: ColorPickerButton):
	var player_index = int(button.get_meta("player_index", 0))
	var selected_color = pending_colors[player_index] if player_index >= 0 and player_index < pending_colors.size() else button.color
	var normal = _make_style(selected_color, GameSettings.theme_color("border_soft"), 1, 7)
	var hover = _make_style(selected_color.lightened(0.08), Color.html("#4cc9f0"), 2, 7)
	var pressed = _make_style(selected_color.darkened(0.08), Color.html("#4cc9f0"), 2, 7)
	var text_color = _readable_text_color(selected_color)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", hover)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_color_override("font_disabled_color", GameSettings.theme_color("disabled_text"))

func _apply_color_swatch_frame_theme(frame: PanelContainer):
	frame.add_theme_stylebox_override("panel", _make_style(GameSettings.theme_color("panel_alt"), GameSettings.theme_color("border_soft"), 1, 6))

func _readable_text_color(bg: Color) -> Color:
	var luminance = bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114
	return Color.html("#10151d") if luminance > 0.55 else Color.html("#f7f8fb")

func _animate_open():
	if is_instance_valid(panel_tween):
		panel_tween.kill()
	modulate = Color(1, 1, 1, 0)
	if content_panel:
		var panel_size = content_panel.size if content_panel.size.x > 0.0 and content_panel.size.y > 0.0 else content_panel.custom_minimum_size
		content_panel.pivot_offset = panel_size * 0.5
		content_panel.modulate = Color(1, 1, 1, 0)
		content_panel.scale = Vector2(0.94, 0.94)
	panel_tween = create_tween()
	panel_tween.set_parallel(true)
	panel_tween.tween_property(self, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if content_panel:
		panel_tween.tween_property(content_panel, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.03)
		panel_tween.tween_property(content_panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.03)

func _hide_panel():
	if is_instance_valid(panel_tween):
		panel_tween.kill()
	panel_tween = create_tween()
	panel_tween.tween_property(self, "modulate:a", 0.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	panel_tween.tween_callback(func():
		hide()
		modulate = Color.WHITE
	)

func _start_capture(action_id: String):
	pending_action = action_id
	_refresh()

func _on_ratio_selected(index: int):
	if index < 0 or index >= GameSettings.SCREEN_RATIOS.size():
		return
	pending_ratio_id = GameSettings.SCREEN_RATIOS[index]["id"]
	_refresh_apply_state()

func _on_theme_selected(index: int):
	if index < 0 or index >= GameSettings.THEME_MODES.size():
		return
	pending_theme_id = GameSettings.THEME_MODES[index]["id"]
	_refresh_apply_state()

func _on_profile_private_toggled(enabled: bool):
	if suppress_setting_changes:
		return
	pending_profile_private = enabled
	_refresh_apply_state()

func _on_ai_enabled_toggled(enabled: bool):
	if suppress_setting_changes:
		return
	pending_ai_enabled = enabled
	if not pending_ai_enabled:
		pending_ai_auto_upload = false
		if ai_auto_upload_toggle:
			suppress_setting_changes = true
			ai_auto_upload_toggle.button_pressed = false
			suppress_setting_changes = false
	if ai_auto_upload_toggle:
		ai_auto_upload_toggle.disabled = not pending_ai_enabled
	_refresh_apply_state()

func _on_ai_auto_upload_toggled(enabled: bool):
	if suppress_setting_changes:
		return
	pending_ai_auto_upload = enabled and pending_ai_enabled
	_refresh_apply_state()

func _on_player_color_selected(index: int, player_index: int):
	if suppress_setting_changes:
		return
	if player_index < 0 or player_index >= pending_colors.size():
		return
	if index < 0 or index >= GameSettings.COLOR_PRESETS.size():
		return
	pending_colors[player_index] = GameSettings.COLOR_PRESETS[index]["color"]
	_sync_color_swatch(player_index)
	_refresh_apply_state()

func _on_player_custom_color_changed(color_value: Color, player_index: int):
	if suppress_setting_changes:
		return
	if player_index < 0 or player_index >= pending_colors.size():
		return
	pending_colors[player_index] = color_value
	_sync_color_swatch(player_index)
	_refresh_apply_state()

func _reset_colors():
	pending_colors = []
	for color in GameSettings.DEFAULT_COLORS:
		pending_colors.append(color)
	_sync_setting_controls()
	_refresh_apply_state()

func _reset_keys():
	pending_binding_specs = KeyBindings.default_binding_specs()
	pending_action = ""
	_refresh_apply_state()
	_refresh()

func _apply_settings():
	GameSettings.save_player_colors(pending_colors)
	KeyBindings.apply_binding_specs(pending_binding_specs)
	GameSettings.set_ratio_id(pending_ratio_id)
	GameSettings.set_theme_id(pending_theme_id)
	GameSettings.set_profile_private(pending_profile_private)
	GameSettings.set_ai_enabled(pending_ai_enabled)
	GameSettings.set_ai_auto_upload_enabled(pending_ai_auto_upload and pending_ai_enabled)
	_load_pending_settings()
	_sync_setting_controls()
	_apply_theme()
	_refresh_apply_state("Settings applied.")
	var parent_node = get_parent()
	if parent_node and parent_node.has_method("_on_settings_applied"):
		parent_node._on_settings_applied()

func _load_pending_settings():
	pending_ratio_id = GameSettings.get_ratio_id()
	pending_theme_id = GameSettings.get_theme_id()
	pending_profile_private = GameSettings.is_profile_private()
	pending_ai_enabled = GameSettings.is_ai_enabled()
	pending_ai_auto_upload = GameSettings.is_ai_auto_upload_enabled() and pending_ai_enabled
	pending_colors = GameSettings.load_player_colors()
	pending_binding_specs = KeyBindings.load_binding_specs()
	settings_dirty = false

func _sync_setting_controls():
	suppress_setting_changes = true
	if ratio_select:
		for i in range(GameSettings.SCREEN_RATIOS.size()):
			if GameSettings.SCREEN_RATIOS[i]["id"] == pending_ratio_id:
				ratio_select.select(i)
				break
	if theme_select:
		for i in range(GameSettings.THEME_MODES.size()):
			if GameSettings.THEME_MODES[i]["id"] == pending_theme_id:
				theme_select.select(i)
				break
	if profile_private_toggle:
		profile_private_toggle.button_pressed = pending_profile_private
	if ai_enabled_toggle:
		ai_enabled_toggle.button_pressed = pending_ai_enabled
	if ai_auto_upload_toggle:
		ai_auto_upload_toggle.button_pressed = pending_ai_auto_upload
		ai_auto_upload_toggle.disabled = not pending_ai_enabled
	if color_selects.size() > 0:
		for i in range(min(color_selects.size(), pending_colors.size())):
			color_selects[i].select(GameSettings.closest_color_preset_index(pending_colors[i]))
			_sync_color_swatch(i)
	suppress_setting_changes = false

func _refresh_apply_state(message: String = ""):
	settings_dirty = _has_pending_setting_changes()
	if apply_btn:
		apply_btn.disabled = not settings_dirty
	if not settings_status_label:
		return
	if not message.is_empty():
		settings_status_label.text = message
	elif settings_dirty:
		settings_status_label.text = "Unsaved settings changes."
	else:
		settings_status_label.text = "No pending settings changes."

func _has_pending_setting_changes() -> bool:
	if pending_ratio_id != GameSettings.get_ratio_id():
		return true
	if pending_theme_id != GameSettings.get_theme_id():
		return true
	if pending_profile_private != GameSettings.is_profile_private():
		return true
	if pending_ai_enabled != GameSettings.is_ai_enabled():
		return true
	if pending_ai_auto_upload != (GameSettings.is_ai_auto_upload_enabled() and pending_ai_enabled):
		return true
	var saved_colors = GameSettings.load_player_colors()
	if pending_colors.size() != saved_colors.size():
		return true
	for i in range(pending_colors.size()):
		if pending_colors[i] != saved_colors[i]:
			return true
	var saved_bindings = KeyBindings.load_binding_specs()
	for action in KeyBindings.get_actions():
		var action_id = action["id"]
		if not _binding_specs_equal(pending_binding_specs.get(action_id, action["default"]), saved_bindings.get(action_id, action["default"])):
			return true
	return false

func _binding_specs_equal(a: Dictionary, b: Dictionary) -> bool:
	return KeyBindings.specs_equal(a, b)

func _sync_color_swatch(player_index: int):
	if player_index < 0 or player_index >= color_swatches.size() or player_index >= pending_colors.size():
		return
	color_swatches[player_index].color = pending_colors[player_index]
	if player_index < color_picker_buttons.size():
		var was_suppressed = suppress_setting_changes
		suppress_setting_changes = true
		color_picker_buttons[player_index].color = pending_colors[player_index]
		_apply_color_picker_theme(color_picker_buttons[player_index])
		suppress_setting_changes = was_suppressed

func _refresh():
	for action in KeyBindings.get_actions():
		var action_id = action["id"]
		var button = binding_rows.get(action_id)
		if not button:
			continue
		if pending_action == action_id:
			button.text = "Press input..."
		else:
			button.text = KeyBindings.describe_spec(pending_binding_specs.get(action_id, action["default"]))
			if not bool(action.get("editable", true)):
				button.text += " (fixed)"
	if pending_action.is_empty():
		prompt_label.text = "Select a binding, then press a key, mouse button, or controller input."
	else:
		prompt_label.text = "Binding " + KeyBindings.get_action_label(pending_action) + ". Press Esc to cancel."

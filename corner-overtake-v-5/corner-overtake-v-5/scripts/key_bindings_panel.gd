extends ColorRect

var KeyBindings = preload("res://scripts/key_bindings.gd")
var GameSettings = preload("res://scripts/game_settings.gd")

var rows = {}
var pending_action = ""
var prompt_label: Label
var content_panel: PanelContainer
var panel_tween: Tween

func _ready():
	color = GameSettings.theme_color("overlay")
	mouse_filter = Control.MOUSE_FILTER_STOP
	KeyBindings.ensure_actions()
	_build_ui()
	hide()

func _input(event):
	if not visible or pending_action.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			pending_action = ""
			_refresh()
			get_viewport().set_input_as_handled()
			return
		KeyBindings.set_action_event(pending_action, event)
		pending_action = ""
		_refresh()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		KeyBindings.set_action_event(pending_action, event)
		pending_action = ""
		_refresh()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		KeyBindings.set_action_event(pending_action, event)
		pending_action = ""
		_refresh()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion and abs(event.axis_value) >= 0.55:
		KeyBindings.set_action_event(pending_action, event)
		pending_action = ""
		_refresh()
		get_viewport().set_input_as_handled()

func show_panel():
	KeyBindings.ensure_actions()
	show()
	pending_action = ""
	_apply_theme()
	_animate_open()
	_refresh()

func _build_ui():
	var center = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	add_child(center)

	content_panel = PanelContainer.new()
	content_panel.custom_minimum_size = Vector2(620, 680)
	center.add_child(content_panel)

	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	content_panel.add_child(margin)

	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 12)
	margin.add_child(stack)

	var title = Label.new()
	title.text = "Key Bindings"
	title.add_theme_font_size_override("font_size", 30)
	_register_label(title, "text")
	stack.add_child(title)

	prompt_label = Label.new()
	prompt_label.text = "Select a binding, then press a key, mouse button, or controller input."
	prompt_label.add_theme_font_size_override("font_size", 15)
	_register_label(prompt_label, "text_muted")
	stack.add_child(prompt_label)

	var list = GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("h_separation", 12)
	list.add_theme_constant_override("v_separation", 8)
	stack.add_child(list)

	for action in KeyBindings.get_actions():
		var label = Label.new()
		label.text = action["label"]
		label.add_theme_font_size_override("font_size", 16)
		_register_label(label, "text")
		label.custom_minimum_size = Vector2(230, 38)
		list.add_child(label)

		var button = Button.new()
		button.custom_minimum_size = Vector2(250, 38)
		button.add_theme_font_size_override("font_size", 15)
		if bool(action.get("editable", true)):
			button.pressed.connect(_start_capture.bind(action["id"]))
		else:
			button.disabled = true
		_register_button(button)
		list.add_child(button)
		rows[action["id"]] = button

	var footer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	stack.add_child(footer)

	var reset_btn = _make_footer_button("Reset")
	var close_btn = _make_footer_button("Close")
	footer.add_child(reset_btn)
	footer.add_child(close_btn)
	reset_btn.pressed.connect(_reset_defaults)
	close_btn.pressed.connect(_hide_panel)
	_apply_theme()

func _make_footer_button(text_value: String) -> Button:
	var button = Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(130, 44)
	button.add_theme_font_size_override("font_size", 16)
	_register_button(button)
	return button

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
	_apply_theme_recursive(self)

func _apply_theme_recursive(node: Node):
	if node is Label and node.has_meta("theme_text_role"):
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

func _reset_defaults():
	KeyBindings.reset_to_defaults()
	pending_action = ""
	_refresh()

func _refresh():
	for action in KeyBindings.get_actions():
		var action_id = action["id"]
		var button = rows.get(action_id)
		if not button:
			continue
		if pending_action == action_id:
			button.text = "Press input..."
		else:
			button.text = KeyBindings.describe_action(action_id)
			if not bool(action.get("editable", true)):
				button.text += " (fixed)"
	if pending_action.is_empty():
		prompt_label.text = "Select a binding, then press a key, mouse button, or controller input."
	else:
		prompt_label.text = "Binding " + KeyBindings.get_action_label(pending_action) + ". Press Esc to cancel."

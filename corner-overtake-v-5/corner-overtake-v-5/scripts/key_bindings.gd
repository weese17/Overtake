extends RefCounted

const CONFIG_PATH = "user://keybindings.cfg"

const ACTIONS = [
	{"id": "move_up", "label": "Move Up", "default": {"type": "key", "keycode": KEY_W}},
	{"id": "move_left", "label": "Move Left", "default": {"type": "key", "keycode": KEY_A}},
	{"id": "move_down", "label": "Move Down", "default": {"type": "key", "keycode": KEY_S}},
	{"id": "move_right", "label": "Move Right", "default": {"type": "key", "keycode": KEY_D}},
	{"id": "rotate_piece", "label": "Rotate", "default": {"type": "key", "keycode": KEY_R}},
	{"id": "flip_piece", "label": "Flip", "default": {"type": "key", "keycode": KEY_F}},
	{"id": "next_piece", "label": "Next Piece", "default": {"type": "key", "keycode": KEY_TAB}},
	{"id": "previous_piece", "label": "Previous Piece", "default": {"type": "key", "keycode": KEY_TAB, "shift": true}},
	{"id": "place_piece_primary", "label": "Place Piece 1", "default": {"type": "key", "keycode": KEY_ENTER}},
	{"id": "place_piece_secondary", "label": "Place Piece 2", "default": {"type": "key", "keycode": KEY_SPACE}},
	{"id": "place_piece_mouse", "label": "Place Piece Mouse", "default": {"type": "mouse", "button": MOUSE_BUTTON_RIGHT}, "editable": false},
	{"id": "undo_stage", "label": "Clear Stage", "default": {"type": "key", "keycode": KEY_BACKSPACE}},
]

const CONTROLLER_DEFAULTS = {
	"move_up": [
		{"type": "joy_button", "button": JOY_BUTTON_DPAD_UP},
		{"type": "joy_axis", "axis": JOY_AXIS_LEFT_Y, "value": -1.0},
	],
	"move_left": [
		{"type": "joy_button", "button": JOY_BUTTON_DPAD_LEFT},
		{"type": "joy_axis", "axis": JOY_AXIS_LEFT_X, "value": -1.0},
	],
	"move_down": [
		{"type": "joy_button", "button": JOY_BUTTON_DPAD_DOWN},
		{"type": "joy_axis", "axis": JOY_AXIS_LEFT_Y, "value": 1.0},
	],
	"move_right": [
		{"type": "joy_button", "button": JOY_BUTTON_DPAD_RIGHT},
		{"type": "joy_axis", "axis": JOY_AXIS_LEFT_X, "value": 1.0},
	],
	"rotate_piece": [
		{"type": "joy_button", "button": JOY_BUTTON_Y},
	],
	"flip_piece": [
		{"type": "joy_button", "button": JOY_BUTTON_X},
	],
	"next_piece": [
		{"type": "joy_button", "button": JOY_BUTTON_RIGHT_SHOULDER},
	],
	"previous_piece": [
		{"type": "joy_button", "button": JOY_BUTTON_LEFT_SHOULDER},
	],
	"place_piece_primary": [
		{"type": "joy_button", "button": JOY_BUTTON_A},
	],
	"undo_stage": [
		{"type": "joy_button", "button": JOY_BUTTON_B},
	],
}

static func ensure_actions():
	for action in ACTIONS:
		var action_id = action["id"]
		if not InputMap.has_action(action_id):
			InputMap.add_action(action_id)
	load_bindings()

static func load_bindings():
	var config = ConfigFile.new()
	var loaded = config.load(CONFIG_PATH) == OK
	for action in ACTIONS:
		var action_id = action["id"]
		var spec = action["default"]
		if loaded and bool(action.get("editable", true)):
			spec = config.get_value("bindings", action_id, spec)
		_set_action_event(action_id, spec)
	_add_controller_defaults()

static func reset_to_defaults():
	for action in ACTIONS:
		_set_action_event(action["id"], action["default"])
	_add_controller_defaults()
	save_bindings()

static func set_action_event(action_id: String, event: InputEvent):
	_set_action_event(action_id, _event_to_spec(event))
	_add_controller_defaults()
	save_bindings()

static func load_binding_specs() -> Dictionary:
	var specs = {}
	var config = ConfigFile.new()
	var loaded = config.load(CONFIG_PATH) == OK
	for action in ACTIONS:
		var action_id = action["id"]
		var spec = action["default"]
		if loaded and bool(action.get("editable", true)):
			spec = config.get_value("bindings", action_id, spec)
		specs[action_id] = spec
	return specs

static func default_binding_specs() -> Dictionary:
	var specs = {}
	for action in ACTIONS:
		specs[action["id"]] = action["default"]
	return specs

static func apply_binding_specs(specs: Dictionary):
	for action in ACTIONS:
		var action_id = action["id"]
		var spec = specs.get(action_id, action["default"])
		_set_action_event(action_id, spec)
	_add_controller_defaults()
	save_bindings()

static func event_to_spec(event: InputEvent) -> Dictionary:
	return _event_to_spec(event)

static func describe_spec(spec: Dictionary) -> String:
	var event = _spec_to_event(spec)
	if not event:
		return "Unbound"
	return _event_label(event)

static func specs_equal(a: Dictionary, b: Dictionary) -> bool:
	return _specs_equal(a, b)

static func save_bindings():
	var config = ConfigFile.new()
	for action in ACTIONS:
		var action_id = action["id"]
		var events = InputMap.action_get_events(action_id)
		if events.size() > 0:
			config.set_value("bindings", action_id, _event_to_spec(events[0]))
	config.save(CONFIG_PATH)

static func get_actions() -> Array:
	return ACTIONS

static func get_action_label(action_id: String) -> String:
	for action in ACTIONS:
		if action["id"] == action_id:
			return action["label"]
	return action_id

static func describe_action(action_id: String) -> String:
	var events = InputMap.action_get_events(action_id)
	if events.is_empty():
		return "Unbound"
	return _event_label(events[0])

static func _set_action_event(action_id: String, spec: Dictionary):
	InputMap.action_erase_events(action_id)
	var event = _spec_to_event(spec)
	if event:
		InputMap.action_add_event(action_id, event)

static func _spec_to_event(spec: Dictionary) -> InputEvent:
	var input_type = str(spec.get("type", "key"))
	if input_type == "mouse":
		var mouse_event = InputEventMouseButton.new()
		mouse_event.button_index = int(spec.get("button", MOUSE_BUTTON_RIGHT))
		return mouse_event
	if input_type == "joy_button":
		var joy_button_event = InputEventJoypadButton.new()
		joy_button_event.button_index = int(spec.get("button", JOY_BUTTON_A))
		return joy_button_event
	if input_type == "joy_axis":
		var joy_axis_event = InputEventJoypadMotion.new()
		joy_axis_event.axis = int(spec.get("axis", JOY_AXIS_LEFT_X))
		joy_axis_event.axis_value = float(spec.get("value", 1.0))
		return joy_axis_event
	var key_event = InputEventKey.new()
	key_event.keycode = int(spec.get("keycode", 0))
	key_event.shift_pressed = bool(spec.get("shift", false))
	key_event.ctrl_pressed = bool(spec.get("ctrl", false))
	key_event.alt_pressed = bool(spec.get("alt", false))
	key_event.meta_pressed = bool(spec.get("meta", false))
	return key_event

static func _event_to_spec(event: InputEvent) -> Dictionary:
	if event is InputEventMouseButton:
		return {
			"type": "mouse",
			"button": event.button_index,
		}
	if event is InputEventJoypadButton:
		return {
			"type": "joy_button",
			"button": event.button_index,
		}
	if event is InputEventJoypadMotion:
		return {
			"type": "joy_axis",
			"axis": event.axis,
			"value": -1.0 if event.axis_value < 0.0 else 1.0,
		}
	if event is InputEventKey:
		return {
			"type": "key",
			"keycode": event.keycode,
			"shift": event.shift_pressed,
			"ctrl": event.ctrl_pressed,
			"alt": event.alt_pressed,
			"meta": event.meta_pressed,
		}
	return {"type": "key", "keycode": 0}

static func _event_label(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				return "Left Click"
			MOUSE_BUTTON_RIGHT:
				return "Right Click"
			MOUSE_BUTTON_MIDDLE:
				return "Middle Click"
			_:
				return "Mouse " + str(event.button_index)
	if event is InputEventJoypadButton:
		return _joy_button_label(event.button_index)
	if event is InputEventJoypadMotion:
		return _joy_axis_label(event.axis, event.axis_value)
	if event is InputEventKey:
		var parts = []
		if event.ctrl_pressed:
			parts.append("Ctrl")
		if event.alt_pressed:
			parts.append("Alt")
		if event.shift_pressed:
			parts.append("Shift")
		if event.meta_pressed:
			parts.append("Meta")
		parts.append(OS.get_keycode_string(event.keycode))
		var label = ""
		for i in range(parts.size()):
			if i > 0:
				label += "+"
			label += parts[i]
		return label
	return event.as_text()

static func _add_controller_defaults():
	for action_id in CONTROLLER_DEFAULTS.keys():
		if not InputMap.has_action(action_id):
			continue
		for spec in CONTROLLER_DEFAULTS[action_id]:
			if _action_has_equivalent_event(action_id, spec):
				continue
			var event = _spec_to_event(spec)
			if event:
				InputMap.action_add_event(action_id, event)

static func _action_has_equivalent_event(action_id: String, spec: Dictionary) -> bool:
	for event in InputMap.action_get_events(action_id):
		if _specs_equal(_event_to_spec(event), spec):
			return true
	return false

static func _specs_equal(a: Dictionary, b: Dictionary) -> bool:
	var a_type = str(a.get("type", "key"))
	var b_type = str(b.get("type", "key"))
	if a_type != b_type:
		return false
	if a_type == "mouse" or a_type == "joy_button":
		return int(a.get("button", 0)) == int(b.get("button", 0))
	if a_type == "joy_axis":
		var a_value = -1.0 if float(a.get("value", 1.0)) < 0.0 else 1.0
		var b_value = -1.0 if float(b.get("value", 1.0)) < 0.0 else 1.0
		return int(a.get("axis", 0)) == int(b.get("axis", 0)) and a_value == b_value
	if int(a.get("keycode", 0)) != int(b.get("keycode", 0)):
		return false
	if bool(a.get("shift", false)) != bool(b.get("shift", false)):
		return false
	if bool(a.get("ctrl", false)) != bool(b.get("ctrl", false)):
		return false
	if bool(a.get("alt", false)) != bool(b.get("alt", false)):
		return false
	if bool(a.get("meta", false)) != bool(b.get("meta", false)):
		return false
	return true

static func _joy_button_label(button_index: int) -> String:
	match button_index:
		JOY_BUTTON_A:
			return "Controller A"
		JOY_BUTTON_B:
			return "Controller B"
		JOY_BUTTON_X:
			return "Controller X"
		JOY_BUTTON_Y:
			return "Controller Y"
		JOY_BUTTON_LEFT_SHOULDER:
			return "Left Shoulder"
		JOY_BUTTON_RIGHT_SHOULDER:
			return "Right Shoulder"
		JOY_BUTTON_BACK:
			return "Controller Back"
		JOY_BUTTON_START:
			return "Controller Start"
		JOY_BUTTON_LEFT_STICK:
			return "Left Stick Press"
		JOY_BUTTON_RIGHT_STICK:
			return "Right Stick Press"
		JOY_BUTTON_DPAD_UP:
			return "D-Pad Up"
		JOY_BUTTON_DPAD_DOWN:
			return "D-Pad Down"
		JOY_BUTTON_DPAD_LEFT:
			return "D-Pad Left"
		JOY_BUTTON_DPAD_RIGHT:
			return "D-Pad Right"
		_:
			return "Controller Button " + str(button_index)

static func _joy_axis_label(axis_index: int, axis_value: float) -> String:
	match axis_index:
		JOY_AXIS_LEFT_X:
			return "Left Stick Right" if axis_value > 0.0 else "Left Stick Left"
		JOY_AXIS_LEFT_Y:
			return "Left Stick Down" if axis_value > 0.0 else "Left Stick Up"
		JOY_AXIS_RIGHT_X:
			return "Right Stick Right" if axis_value > 0.0 else "Right Stick Left"
		JOY_AXIS_RIGHT_Y:
			return "Right Stick Down" if axis_value > 0.0 else "Right Stick Up"
		_:
			return "Controller Axis " + str(axis_index) + (" +" if axis_value > 0.0 else " -")

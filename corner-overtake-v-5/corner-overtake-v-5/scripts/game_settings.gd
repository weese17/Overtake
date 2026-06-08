extends RefCounted

const CONFIG_PATH = "user://game_settings.cfg"
const COLOR_SECTION = "player_colors"
const DISPLAY_SECTION = "display"
const THEME_SECTION = "theme"
const AI_SECTION = "ai"
const PROFILE_SECTION = "profile"
const DEFAULT_WINDOW_SIZE = Vector2i(1920, 1080)

const DEFAULT_COLORS = [
	Color(0.2, 0.5, 1.0),
	Color(1.0, 0.3, 0.2),
	Color(0.2, 0.8, 0.2),
	Color(1.0, 0.8, 0.0),
]

const SCREEN_RATIOS = [
	{"id": "native", "label": "Native", "size": Vector2i.ZERO},
	{"id": "16_9", "label": "16:9", "size": Vector2i(1600, 900)},
	{"id": "16_10", "label": "16:10", "size": Vector2i(1600, 1000)},
	{"id": "4_3", "label": "4:3", "size": Vector2i(1440, 1080)},
	{"id": "21_9", "label": "21:9", "size": Vector2i(1920, 820)},
]

const THEME_MODES = [
	{"id": "black", "label": "Black"},
	{"id": "white", "label": "White"},
]

static var _theme_id_cache = ""
static var _palette_cache = {}
static var _palette_theme_id_cache = ""

const COLOR_PRESETS = [
	{"name": "Blue", "color": Color(0.2, 0.5, 1.0)},
	{"name": "Red", "color": Color(1.0, 0.3, 0.2)},
	{"name": "Green", "color": Color(0.2, 0.8, 0.2)},
	{"name": "Gold", "color": Color(1.0, 0.8, 0.0)},
	{"name": "Purple", "color": Color(0.62, 0.35, 1.0)},
	{"name": "Cyan", "color": Color(0.2, 0.85, 1.0)},
	{"name": "Orange", "color": Color(1.0, 0.52, 0.16)},
	{"name": "Pink", "color": Color(1.0, 0.34, 0.72)},
]

static func load_player_colors() -> Array:
	var config = ConfigFile.new()
	config.load(CONFIG_PATH)
	var colors = []
	for i in range(DEFAULT_COLORS.size()):
		colors.append(config.get_value(COLOR_SECTION, "player_" + str(i), DEFAULT_COLORS[i]))
	return colors

static func save_player_color(player_index: int, color: Color):
	var config = _load_config()
	config.set_value(COLOR_SECTION, "player_" + str(player_index), color)
	config.save(CONFIG_PATH)

static func save_player_colors(colors: Array):
	var config = _load_config()
	for i in range(min(DEFAULT_COLORS.size(), colors.size())):
		config.set_value(COLOR_SECTION, "player_" + str(i), colors[i])
	config.save(CONFIG_PATH)

static func reset_player_colors():
	var config = _load_config()
	for i in range(DEFAULT_COLORS.size()):
		config.set_value(COLOR_SECTION, "player_" + str(i), DEFAULT_COLORS[i])
	config.save(CONFIG_PATH)

static func get_ratio_id() -> String:
	var config = ConfigFile.new()
	config.load(CONFIG_PATH)
	return str(config.get_value(DISPLAY_SECTION, "screen_ratio", "native"))

static func set_ratio_id(ratio_id: String):
	var config = _load_config()
	config.set_value(DISPLAY_SECTION, "screen_ratio", ratio_id)
	config.save(CONFIG_PATH)
	apply_screen_ratio(ratio_id)

static func apply_saved_screen_ratio():
	apply_screen_ratio(get_ratio_id())

static func apply_screen_ratio(ratio_id: String):
	var screen_index = DisplayServer.window_get_current_screen()
	var usable_rect = DisplayServer.screen_get_usable_rect(screen_index)
	for ratio in SCREEN_RATIOS:
		if ratio["id"] != ratio_id:
			continue
		var target_size: Vector2i = ratio["size"]
		if target_size == Vector2i.ZERO:
			if usable_rect.size.x > 0 and usable_rect.size.y > 0:
				target_size = usable_rect.size
			else:
				target_size = DEFAULT_WINDOW_SIZE
		else:
			target_size = _fit_size_to_screen(target_size, usable_rect.size)
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
		DisplayServer.window_set_size(target_size)
		if usable_rect.size.x > 0 and usable_rect.size.y > 0:
			var centered = Vector2i(
				usable_rect.position.x + int((usable_rect.size.x - target_size.x) / 2),
				usable_rect.position.y + int((usable_rect.size.y - target_size.y) / 2)
			)
			DisplayServer.window_set_position(centered)
		return

static func get_ratio_label(ratio_id: String) -> String:
	for ratio in SCREEN_RATIOS:
		if ratio["id"] == ratio_id:
			return ratio["label"]
	return "Native"

static func get_theme_id() -> String:
	if not _theme_id_cache.is_empty():
		return _theme_id_cache
	var config = ConfigFile.new()
	config.load(CONFIG_PATH)
	var theme_id = str(config.get_value(THEME_SECTION, "background", "black"))
	if theme_id != "white":
		theme_id = "black"
	_theme_id_cache = theme_id
	return _theme_id_cache

static func set_theme_id(theme_id: String):
	if theme_id != "white":
		theme_id = "black"
	_theme_id_cache = theme_id
	_palette_cache = {}
	_palette_theme_id_cache = ""
	var config = _load_config()
	config.set_value(THEME_SECTION, "background", theme_id)
	config.save(CONFIG_PATH)

static func is_ai_enabled() -> bool:
	var config = ConfigFile.new()
	config.load(CONFIG_PATH)
	return bool(config.get_value(AI_SECTION, "enabled", true))

static func set_ai_enabled(enabled: bool):
	var config = _load_config()
	config.set_value(AI_SECTION, "enabled", enabled)
	config.save(CONFIG_PATH)

static func is_ai_auto_upload_enabled() -> bool:
	var config = ConfigFile.new()
	config.load(CONFIG_PATH)
	return bool(config.get_value(AI_SECTION, "auto_upload", false))

static func set_ai_auto_upload_enabled(enabled: bool):
	var config = _load_config()
	config.set_value(AI_SECTION, "auto_upload", enabled)
	config.save(CONFIG_PATH)

static func is_profile_private() -> bool:
	var config = ConfigFile.new()
	config.load(CONFIG_PATH)
	return bool(config.get_value(PROFILE_SECTION, "private", true))

static func set_profile_private(is_private: bool):
	var config = _load_config()
	config.set_value(PROFILE_SECTION, "private", is_private)
	config.save(CONFIG_PATH)

static func is_light_mode() -> bool:
	return get_theme_id() == "white"

static func get_background_color() -> Color:
	return theme_color("background")

static func theme_color(color_name: String) -> Color:
	var palette = theme_palette()
	if palette.has(color_name):
		return palette[color_name]
	return palette["text"]

static func theme_palette() -> Dictionary:
	var theme_id = get_theme_id()
	if _palette_theme_id_cache == theme_id and not _palette_cache.is_empty():
		return _palette_cache
	_palette_theme_id_cache = theme_id
	if theme_id == "white":
		_palette_cache = {
			"background": Color.html("#ffffff"),
			"overlay": Color(1.0, 1.0, 1.0, 0.88),
			"panel": Color.html("#f4f6fa"),
			"panel_alt": Color.html("#eef2f7"),
			"panel_soft": Color.html("#e7ecf4"),
			"panel_hover": Color.html("#dde5ef"),
			"panel_selected": Color.html("#dbeafe"),
			"slot": Color.html("#edf2f8"),
			"slot_selected": Color.html("#dfe8f5"),
			"border": Color.html("#b7c3d4"),
			"border_soft": Color.html("#d4dce8"),
			"text": Color.html("#10151d"),
			"text_muted": Color.html("#4a5566"),
			"text_subtle": Color.html("#6b7280"),
			"button_text": Color.html("#10151d"),
			"button_hover_text": Color.html("#05070a"),
			"disabled_text": Color.html("#9aa4b2"),
			"board": Color.html("#e9eef6"),
			"board_cell": Color.html("#f8fafc"),
			"board_border": Color.html("#a8b4c5"),
			"grid_major": Color(0.0, 0.0, 0.0, 0.17),
			"grid_minor": Color(0.0, 0.0, 0.0, 0.08),
			"shadow": Color(0.0, 0.0, 0.0, 0.14),
			"anchor_dot": Color.html("#10151d"),
		}
		return _palette_cache
	_palette_cache = {
		"background": Color.html("#000000"),
		"overlay": Color(0.02, 0.02, 0.025, 0.94),
		"panel": Color.html("#101014"),
		"panel_alt": Color.html("#0b0b0e"),
		"panel_soft": Color.html("#1a1a20"),
		"panel_hover": Color.html("#24242c"),
		"panel_selected": Color.html("#272730"),
		"slot": Color.html("#19191f"),
		"slot_selected": Color.html("#2a2a33"),
		"border": Color.html("#2e2e3a"),
		"border_soft": Color.html("#343445"),
		"text": Color.html("#f7f8fb"),
		"text_muted": Color.html("#bac1cf"),
		"text_subtle": Color.html("#96a5b7"),
		"button_text": Color.html("#f7f8fb"),
		"button_hover_text": Color.html("#ffffff"),
		"disabled_text": Color.html("#727a88"),
		"board": Color.html("#151515"),
		"board_cell": Color.html("#0d0d10"),
		"board_border": Color.html("#5e5e66"),
		"grid_major": Color(1.0, 1.0, 1.0, 0.14),
		"grid_minor": Color(1.0, 1.0, 1.0, 0.09),
		"shadow": Color(0.0, 0.0, 0.0, 0.28),
		"anchor_dot": Color.html("#111318"),
	}
	return _palette_cache

static func closest_color_preset_index(color: Color) -> int:
	var best_index = 0
	var best_distance = 999999.0
	for i in range(COLOR_PRESETS.size()):
		var preset_color: Color = COLOR_PRESETS[i]["color"]
		var distance = pow(color.r - preset_color.r, 2.0) + pow(color.g - preset_color.g, 2.0) + pow(color.b - preset_color.b, 2.0)
		if distance < best_distance:
			best_distance = distance
			best_index = i
	return best_index

static func _load_config() -> ConfigFile:
	var config = ConfigFile.new()
	config.load(CONFIG_PATH)
	return config

static func _fit_size_to_screen(target_size: Vector2i, usable_size: Vector2i) -> Vector2i:
	if target_size.x <= 0 or target_size.y <= 0 or usable_size.x <= 0 or usable_size.y <= 0:
		return target_size
	var safe_width = max(640.0, float(usable_size.x - 80))
	var safe_height = max(480.0, float(usable_size.y - 80))
	var width_scale = safe_width / float(target_size.x)
	var height_scale = safe_height / float(target_size.y)
	var scale = min(min(width_scale, height_scale), 1.0)
	return Vector2i(max(640, int(round(float(target_size.x) * scale))), max(480, int(round(float(target_size.y) * scale))))

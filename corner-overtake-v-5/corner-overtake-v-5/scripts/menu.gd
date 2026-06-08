extends Control

const GAME_SCENE_PATH = "res://game.tscn"
const SETTINGS_PANEL_SCRIPT = preload("res://scripts/settings_panel.gd")
const RANKED_RULES = preload("res://scripts/ranked_rules.gd")
const AI_TRAINER = preload("res://scripts/ai_trainer.gd")

var GameSettings = preload("res://scripts/game_settings.gd")

const MODE_OPTIONS = [
	{"name": "1v1 Human", "detail": "Two local players", "online": false, "players": 2, "bots": [false, false]},
	{"name": "1v1 Bot", "detail": "Player vs bot", "online": false, "players": 2, "bots": [false, true]},
	{"name": "3 Humans", "detail": "Three local players", "online": false, "players": 3, "bots": [false, false, false]},
	{"name": "1v2 Bots", "detail": "One player, two bots", "online": false, "players": 3, "bots": [false, true, true]},
	{"name": "4 Humans", "detail": "Four local players", "online": false, "players": 4, "bots": [false, false, false, false]},
	{"name": "1v3 Bots", "detail": "One player, three bots", "online": false, "players": 4, "bots": [false, true, true, true]},
	{"name": "2 Humans + 2 Bots", "detail": "Mixed local match", "online": false, "players": 4, "bots": [false, false, true, true]},
	{"name": "1v1 Online Casual", "detail": "Find one opponent", "online": true, "players": 2, "queue": "casual"},
	{"name": "1v1 Online Ranked", "detail": "Ranked duel queue", "online": true, "players": 2, "queue": "ranked"},
	{"name": "1v1v1v1 Online Casual", "detail": "Four-player queue", "online": true, "players": 4, "queue": "casual"},
	{"name": "1v1v1v1 Online Ranked", "detail": "Ranked four-player", "online": true, "players": 4, "queue": "ranked"},
]

const DIFFICULTY_NAMES = ["Easy", "Normal", "Hard", "Expert"]

var selected_mode = 1
var selected_difficulty = 1
var selected_local_queue = "casual"
var selected_help_tab = "rules"
var expanded_section = "online"

var local_players = 2
var local_roster = "bots"
var local_queue = "casual"
var online_players = 2
var ranked_players = 2
var trainer_queue = "casual"
var trainer_ai_mode = "adaptive"

var menu_frame: Control
var left_panel: PanelContainer
var detail_panel: PanelContainer
var profile_panel: PanelContainer
var profile_avatar: Control
var profile_rank_bar: Control
var profile_privacy_value_label: Label
var profile_privacy_detail_label: Label
var profile_ai_button: Button
var start_btn: Button

var mode_kicker_label: Label
var mode_title_label: Label
var mode_description_label: Label
var mode_meta_label: Label
var mode_rules_label: Label
var mode_status_label: Label

var accordion_headers: Dictionary = {}
var accordion_bodies: Dictionary = {}
var accordion_sections: Dictionary = {}
var filter_buttons: Dictionary = {}
var difficulty_buttons: Array[Button] = []
var help_tab_buttons: Dictionary = {}

var settings_panel: ColorRect
var help_panel: ColorRect
var help_content_panel: PanelContainer
var help_body_label: Label
var online_status_panel: ColorRect
var online_status_label: Label
var online_content_panel: PanelContainer

var background_time = 0.0
var intro_tween: Tween
var mode_tween: Tween
var overlay_tween: Tween

func _ready():
	GameSettings.apply_saved_screen_ratio()
	_fit_to_viewport()
	mouse_filter = Control.MOUSE_FILTER_STOP
	for child in get_children():
		remove_child(child)
		child.free()
	_build_menu()
	_build_settings_panel()
	_build_help_panel()
	_build_online_status_panel()
	_apply_online_selection()
	_update_responsive_layout()
	call_deferred("_fit_to_viewport")
	call_deferred("_update_responsive_layout")
	call_deferred("_play_intro_animation")
	queue_redraw()

func _process(delta):
	var viewport_size = get_viewport_rect().size
	if size != viewport_size and viewport_size.x > 0.0 and viewport_size.y > 0.0:
		_fit_to_viewport()
		_update_responsive_layout()
	background_time = fmod(background_time + delta, 120.0)
	queue_redraw()

func _notification(what):
	if what == NOTIFICATION_RESIZED:
		_fit_to_viewport()
		_update_responsive_layout()
		queue_redraw()

func _fit_to_viewport():
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	position = Vector2.ZERO
	var viewport_size = get_viewport_rect().size
	if viewport_size.x > 0.0 and viewport_size.y > 0.0:
		size = viewport_size

func _draw():
	var light_mode = GameSettings.is_light_mode()
	draw_rect(Rect2(Vector2.ZERO, size), GameSettings.get_background_color(), true)
	var stripe_color = Color(0.02, 0.04, 0.07, 0.045) if light_mode else Color(0.45, 0.78, 1.0, 0.035)
	var spacing = 54.0
	var offset = fmod(background_time * 10.0, spacing)
	var x = -spacing + offset
	while x < size.x + size.y:
		draw_line(Vector2(x, 0), Vector2(x - size.y, size.y), stripe_color, 1.0)
		x += spacing
	var accents = [
		{"color": Color.html("#2f8cff"), "pos": Vector2(size.x - 182, 32)},
		{"color": Color.html("#46ff96"), "pos": Vector2(30, size.y - 190)},
		{"color": Color.html("#ffd23f"), "pos": Vector2(size.x - 196, size.y - 196)},
	]
	for i in range(accents.size()):
		var color: Color = accents[i]["color"]
		color.a = (0.045 if light_mode else 0.07) + 0.025 * sin(background_time * 1.2 + i)
		draw_rect(Rect2(accents[i]["pos"], Vector2(148 + i * 12, 148 + i * 12)), color, false, 3.0)
	_draw_background_piece_cards()

func _draw_background_piece_cards():
	if size.x < 900 or size.y < 640:
		return
	var lanes = [
		{"y": 0.18, "speed": 24.0, "phase": 0.12, "scale": 0.76, "color": Color.html("#2f8cff")},
		{"y": 0.52, "speed": -18.0, "phase": 0.52, "scale": 0.70, "color": Color.html("#46ff96")},
		{"y": 0.78, "speed": 20.0, "phase": 0.82, "scale": 0.82, "color": Color.html("#ffd23f")},
	]
	for i in range(lanes.size()):
		var lane = lanes[i]
		var card_size = Vector2(96, 126) * float(lane["scale"])
		var travel_width = size.x + card_size.x * 2.0
		var raw_x = fmod(background_time * float(lane["speed"]) + travel_width * float(lane["phase"]), travel_width)
		if raw_x < 0.0:
			raw_x += travel_width
		var card_pos = Vector2(raw_x - card_size.x, size.y * float(lane["y"]) + sin(background_time + i) * 12.0)
		var bg = GameSettings.theme_color("slot")
		bg.a = 0.22 if GameSettings.is_light_mode() else 0.16
		var border: Color = lane["color"]
		border.a = 0.24
		draw_rect(Rect2(card_pos, card_size), bg, true)
		draw_rect(Rect2(card_pos, card_size), border, false, 1.5)

func _build_menu():
	menu_frame = Control.new()
	menu_frame.name = "MainMenuFrame"
	menu_frame.anchor_right = 1.0
	menu_frame.anchor_bottom = 1.0
	add_child(menu_frame)

	left_panel = _make_corner_panel("LeftAccordionMenu", Color.html("#101014"), Color.html("#2e2e3a"))
	menu_frame.add_child(left_panel)
	_build_left_panel()

	detail_panel = _make_corner_panel("SelectedModeDescription", Color.html("#0b0b0e"), Color.html("#2e2e3a"))
	menu_frame.add_child(detail_panel)
	_build_detail_panel()

	profile_panel = _make_corner_panel("PlayerProfile", Color.html("#101014"), Color.html("#2e2e3a"))
	menu_frame.add_child(profile_panel)
	_build_profile_panel()

	_apply_theme()

func _build_left_panel():
	var stack = _make_panel_stack(left_panel, 10)

	var title = _make_label("Match Setup", 25, Color.html("#f7f8fb"))
	stack.add_child(title)
	var detail = _make_label("Choose a lane, set its filters, then launch.", 13, Color.html("#96a5b7"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(detail)

	_build_online_section(stack)
	_build_ranked_section(stack)
	_build_local_section(stack)
	_build_ai_trainer_section(stack)

	var utility_label = _make_filter_label("Menu")
	stack.add_child(utility_label)
	stack.add_child(_make_menu_button("How To Play", func(): _open_help()))
	stack.add_child(_make_menu_button("Settings", func(): _open_settings()))

func _build_detail_panel():
	var margin = _make_margin(24, 22, 24, 22)
	detail_panel.add_child(margin)

	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 16)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(stack)

	var game_title = _make_label("Corner Overtake", 44, Color.html("#f7f8fb"))
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_title.custom_minimum_size = Vector2(1, 58)
	stack.add_child(game_title)

	var columns = HBoxContainer.new()
	columns.add_theme_constant_override("separation", 14)
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(columns)

	var ranked_column = _make_dashboard_column("Top Ranked")
	columns.add_child(ranked_column)
	ranked_column.add_child(_make_dashboard_line("1. Open Seat", "No ranked data yet"))
	ranked_column.add_child(_make_dashboard_line("2. Open Seat", "Play ranked to appear here"))
	ranked_column.add_child(_make_dashboard_line("3. Open Seat", "Leaderboard pending"))

	var match_column = _make_dashboard_column("Match")
	columns.add_child(match_column)
	match_column.add_child(_make_dashboard_line("News", "Updates, patch notes, and announcements"))

	mode_kicker_label = _make_label("SELECTED MODE", 11, Color.html("#4cc9f0"))
	match_column.add_child(mode_kicker_label)

	mode_title_label = _make_label("", 24, Color.html("#f7f8fb"))
	mode_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_title_label.custom_minimum_size = Vector2(1, 56)
	match_column.add_child(mode_title_label)

	mode_description_label = _make_label("", 12, Color.html("#d4dce8"))
	mode_description_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_description_label.custom_minimum_size = Vector2(1, 82)
	match_column.add_child(mode_description_label)

	mode_meta_label = _make_label("", 12, Color.html("#f7f8fb"))
	mode_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mode_meta_label.custom_minimum_size = Vector2(1, 98)
	match_column.add_child(mode_meta_label)

	start_btn = Button.new()
	start_btn.custom_minimum_size = Vector2(1, 44)
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_btn.add_theme_font_size_override("font_size", 15)
	start_btn.pressed.connect(_start_selected_match)
	_style_button(start_btn, false, Color.html("#4cc9f0"))
	match_column.add_child(start_btn)

	var events_column = _make_dashboard_column("Events")
	columns.add_child(events_column)
	events_column.add_child(_make_friends_online_list())

	mode_rules_label = _make_label("", 1, Color.html("#bac1cf"))
	mode_rules_label.visible = false
	events_column.add_child(mode_rules_label)

	mode_status_label = _make_label("", 1, Color.html("#96a5b7"))
	mode_status_label.visible = false
	events_column.add_child(mode_status_label)

func _make_dashboard_column(title_text: String) -> VBoxContainer:
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var title = _make_label(title_text, 17, Color.html("#f7f8fb"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	return column

func _make_dashboard_line(title_text: String, detail_text: String) -> PanelContainer:
	var card = _make_profile_card()
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	card.add_child(_make_margin_child(stack, 10, 9, 10, 9))

	var title = _make_label(title_text, 13, Color.html("#f7f8fb"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(title)

	var detail = _make_label(detail_text, 11, Color.html("#96a5b7"))
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(detail)
	return card

func _make_friends_online_list() -> PanelContainer:
	var card = _make_profile_card()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	card.add_child(_make_margin_child(stack, 10, 9, 10, 9))

	var title = _make_label("Friends Online", 13, Color.html("#f7f8fb"))
	stack.add_child(title)

	stack.add_child(_make_friend_row("Nova", "In lobby"))
	stack.add_child(_make_friend_row("Mika", "Playing Local"))
	stack.add_child(_make_friend_row("Jax", "Available"))
	stack.add_child(_make_friend_row("Riley", "Online"))
	stack.add_child(_make_friend_row("Sam", "Online"))
	stack.add_child(_make_friend_row("Avery", "In menus"))
	stack.add_child(_make_friend_row("Kai", "Online"))
	stack.add_child(_make_friend_row("Jordan", "Watching"))
	stack.add_child(_make_friend_row("Tess", "Available"))
	stack.add_child(_make_friend_row("Morgan", "Online"))
	stack.add_child(_make_friend_row("Lee", "Idle"))
	stack.add_child(_make_friend_row("Casey", "Online"))
	return card

func _make_friend_row(friend_name: String, status_text: String) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var dot = ColorRect.new()
	dot.color = Color.html("#46ff96")
	dot.custom_minimum_size = Vector2(9, 9)
	row.add_child(dot)

	var text_stack = VBoxContainer.new()
	text_stack.add_theme_constant_override("separation", 1)
	text_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text_stack)

	var name_label = _make_label(friend_name, 15, Color.html("#f7f8fb"))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_stack.add_child(name_label)

	var status_label = _make_label(status_text, 11, Color.html("#96a5b7"))
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_stack.add_child(status_label)
	return row

func _build_profile_panel():
	var margin = _make_margin(12, 12, 12, 12)
	profile_panel.add_child(margin)

	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(scroll)

	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)

	var title = _make_label("Player", 12, Color.html("#96a5b7"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)

	profile_avatar = Control.new()
	profile_avatar.custom_minimum_size = Vector2(116, 116)
	profile_avatar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_avatar.draw.connect(_draw_profile_avatar.bind(profile_avatar))
	stack.add_child(profile_avatar)

	var name_label = _make_label("Player One", 18, Color.html("#f7f8fb"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(name_label)

	var identity_row = HBoxContainer.new()
	identity_row.add_theme_constant_override("separation", 8)
	identity_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(identity_row)
	identity_row.add_child(_make_profile_privacy_card())
	identity_row.add_child(_make_profile_feature_card("Level", "LV 1", "0 XP"))

	stack.add_child(_make_rank_card())
	stack.add_child(_make_win_loss_card())

	var stats_row = HBoxContainer.new()
	stats_row.add_theme_constant_override("separation", 8)
	stats_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(stats_row)
	stats_row.add_child(_make_profile_feature_card("ELO", "0", "Unrated"))
	stats_row.add_child(_make_profile_feature_card("Badges", "0", "None yet"))

	var activity_row = HBoxContainer.new()
	activity_row.add_theme_constant_override("separation", 8)
	activity_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(activity_row)
	activity_row.add_child(_make_profile_feature_card("Matches", "0", "No games yet"))
	activity_row.add_child(_make_profile_feature_card("Wins", "0", "No wins yet"))

	stack.add_child(_make_profile_feature_card("Favorite Mode", "Local 1v1", "Most played setup."))

	var spacer = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(spacer)

	profile_ai_button = _make_action_button("Play Against My AI Self", func(): _start_ai_trainer_match(), Color.html("#ff9f45"))
	stack.add_child(profile_ai_button)

func _make_rank_card() -> PanelContainer:
	var card = _make_profile_card()
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 7)
	card.add_child(_make_margin_child(stack, 9, 8, 9, 8))

	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	stack.add_child(header)

	var rank_name = _make_label("Unranked", 13, Color.html("#f7f8fb"))
	rank_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(rank_name)

	var rank_percent = _make_label("0%", 12, Color.html("#96a5b7"))
	rank_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(rank_percent)

	profile_rank_bar = Control.new()
	profile_rank_bar.custom_minimum_size = Vector2(1, 14)
	profile_rank_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_rank_bar.draw.connect(_draw_rank_progress.bind(profile_rank_bar))
	stack.add_child(profile_rank_bar)
	return card

func _make_win_loss_card() -> PanelContainer:
	var card = _make_profile_card()
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 4)
	card.add_child(_make_margin_child(stack, 9, 8, 9, 8))

	var title = _make_label("Win / Loss Ratio", 11, Color.html("#96a5b7"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)

	var record = _make_label("0W / 0L", 18, Color.html("#f7f8fb"))
	record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(record)

	var ratio = _make_label("No ranked record yet", 12, Color.html("#96a5b7"))
	ratio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(ratio)
	return card

func _make_profile_privacy_card() -> PanelContainer:
	var card = _make_profile_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	card.add_child(_make_margin_child(stack, 8, 7, 8, 7))

	var title = _make_label("Privacy", 11, Color.html("#96a5b7"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)

	profile_privacy_value_label = _make_label("", 15, Color.html("#f7f8fb"))
	profile_privacy_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	profile_privacy_value_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(profile_privacy_value_label)

	profile_privacy_detail_label = _make_label("", 11, Color.html("#96a5b7"))
	profile_privacy_detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	profile_privacy_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(profile_privacy_detail_label)

	_refresh_profile_privacy()
	return card

func _refresh_profile_privacy():
	var is_private = GameSettings.is_profile_private()
	if profile_privacy_value_label:
		profile_privacy_value_label.text = "Private" if is_private else "Public"
	if profile_privacy_detail_label:
		profile_privacy_detail_label.text = "Hidden" if is_private else "Visible"

func _make_profile_feature_card(title_text: String, value_text: String, detail_text: String) -> PanelContainer:
	var card = _make_profile_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 3)
	card.add_child(_make_margin_child(stack, 8, 7, 8, 7))

	var title = _make_label(title_text, 11, Color.html("#96a5b7"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)

	var value = _make_label(value_text, 15, Color.html("#f7f8fb"))
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(value)

	if not detail_text.is_empty():
		var detail = _make_label(detail_text, 11, Color.html("#96a5b7"))
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stack.add_child(detail)
	return card

func _make_profile_card() -> PanelContainer:
	var card = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_panel_theme_meta(card, "panel_alt", GameSettings.theme_color("border_soft"), 1, 8)
	return card

func _build_local_section(parent: VBoxContainer):
	var body = _add_accordion_section(parent, "local", "Local", "Humans and bots on this machine.")
	body.add_child(_make_filter_label("Game Mode"))
	body.add_child(_make_filter_row([
		{"key": "local_players_2", "text": "1v1", "action": func(): _set_local_players(2)},
		{"key": "local_players_4", "text": "1v1v1v1", "action": func(): _set_local_players(4)},
	], Color.html("#46ff96")))
	body.add_child(_make_filter_label("Players"))
	body.add_child(_make_filter_row([
		{"key": "local_roster_humans", "text": "Humans", "action": func(): _set_local_roster("humans")},
		{"key": "local_roster_bots", "text": "Bots", "action": func(): _set_local_roster("bots")},
		{"key": "local_roster_mixed", "text": "Mixed", "action": func(): _set_local_roster("mixed")},
	], Color.html("#4cc9f0")))
	body.add_child(_make_filter_label("Rules"))
	body.add_child(_make_filter_row([
		{"key": "local_queue_casual", "text": "Casual", "action": func(): _set_local_queue_filter("casual")},
		{"key": "local_queue_ranked", "text": "Ranked Rules", "action": func(): _set_local_queue_filter("ranked")},
	], Color.html("#ffd23f")))
	body.add_child(_make_filter_label("Bot Difficulty"))
	var difficulty_row = HBoxContainer.new()
	difficulty_row.add_theme_constant_override("separation", 6)
	difficulty_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(difficulty_row)
	for i in range(DIFFICULTY_NAMES.size()):
		var button = Button.new()
		button.text = DIFFICULTY_NAMES[i]
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(1, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 12)
		button.pressed.connect(set_difficulty.bind(i))
		difficulty_row.add_child(button)
		difficulty_buttons.append(button)
	body.add_child(_make_action_button("Start Local", func(): _start_local_match(), Color.html("#46ff96")))

func _build_ai_trainer_section(parent: VBoxContainer):
	var body = _add_accordion_section(parent, "trainer", "AI", "Learns your style and adapts.")
	body.add_child(_make_filter_label("Rules"))
	body.add_child(_make_filter_row([
		{"key": "trainer_queue_casual", "text": "Casual", "action": func(): _set_trainer_queue("casual")},
		{"key": "trainer_queue_ranked", "text": "Ranked Rules", "action": func(): _set_trainer_queue("ranked")},
	], Color.html("#ff9f45")))
	body.add_child(_make_filter_label("AI Mode"))
	body.add_child(_make_filter_row([
		{"key": "trainer_mode_adaptive", "text": "Adaptive", "action": func(): _set_trainer_ai_mode("adaptive")},
		{"key": "trainer_mode_brutal", "text": "Brutal", "action": func(): _set_trainer_ai_mode("brutal")},
	], Color.html("#ff5f4f")))
	var profile = _make_label(AI_TRAINER.describe_profile("player"), 12, Color.html("#bac1cf"))
	profile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(profile)
	var disclosure = _make_label("Disclosure: this is a local AI profile. When friends-list sharing is available, the newest version can be uploaded so friends can download it and play against it locally. Until then, it stays on this machine.", 11, Color.html("#96a5b7"))
	disclosure.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(disclosure)
	body.add_child(_make_action_button("Start AI", func(): _start_ai_trainer_match(), Color.html("#ff9f45")))

func _build_online_section(parent: VBoxContainer):
	var body = _add_accordion_section(parent, "online", "Online", "Casual queue filters.")
	body.add_child(_make_filter_label("Game Mode"))
	body.add_child(_make_filter_row([
		{"key": "online_players_2", "text": "1v1", "action": func(): _set_online_players(2)},
		{"key": "online_players_4", "text": "1v1v1v1", "action": func(): _set_online_players(4)},
	], Color.html("#4cc9f0")))
	body.add_child(_make_action_button("Find Casual", func(): _start_online_match(), Color.html("#4cc9f0")))

func _build_ranked_section(parent: VBoxContainer):
	var body = _add_accordion_section(parent, "ranked", "Ranked", "Ranked queues with clocks and tie-breaks.")
	body.add_child(_make_filter_label("Game Mode"))
	body.add_child(_make_filter_row([
		{"key": "ranked_players_2", "text": "1v1", "action": func(): _set_ranked_players(2)},
		{"key": "ranked_players_4", "text": "1v1v1v1", "action": func(): _set_ranked_players(4)},
	], Color.html("#ffd23f")))
	body.add_child(_make_action_button("Find Ranked", func(): _start_ranked_match(), Color.html("#ffd23f")))

func _add_accordion_section(parent: VBoxContainer, section_id: String, title: String, detail: String) -> VBoxContainer:
	var wrapper = VBoxContainer.new()
	wrapper.add_theme_constant_override("separation", 6)
	wrapper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(wrapper)

	var header = Button.new()
	header.text = title + "\n" + detail
	header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	header.custom_minimum_size = Vector2(1, 52)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_font_size_override("font_size", 14)
	header.pressed.connect(_set_expanded_section.bind(section_id))
	wrapper.add_child(header)
	accordion_sections[section_id] = wrapper
	accordion_headers[section_id] = header

	var body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrapper.add_child(body)
	accordion_bodies[section_id] = body
	return body

func _build_settings_panel():
	settings_panel = ColorRect.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.set_script(SETTINGS_PANEL_SCRIPT)
	settings_panel.anchor_right = 1.0
	settings_panel.anchor_bottom = 1.0
	add_child(settings_panel)
	settings_panel.hide()

func _build_help_panel():
	help_panel = ColorRect.new()
	help_panel.name = "HelpPanel"
	help_panel.anchor_right = 1.0
	help_panel.anchor_bottom = 1.0
	help_panel.color = GameSettings.theme_color("overlay")
	help_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(help_panel)

	var center = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	help_panel.add_child(center)

	help_content_panel = PanelContainer.new()
	help_content_panel.custom_minimum_size = Vector2(680, 560)
	_set_panel_theme_meta(help_content_panel, "panel", Color.html("#4cc9f0"), 2, 8)
	center.add_child(help_content_panel)

	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 14)
	help_content_panel.add_child(_make_margin_child(stack, 34, 28, 34, 28))

	var title = _make_label("How to Play", 34, Color.html("#f7f8fb"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(title)

	var tab_row = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	tab_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_child(tab_row)

	for tab in [
		{"id": "rules", "label": "Rules"},
		{"id": "controls", "label": "Controls"},
		{"id": "ranked", "label": "Ranked"},
		{"id": "credits", "label": "Credits"},
	]:
		var tab_button = Button.new()
		tab_button.text = tab["label"]
		tab_button.toggle_mode = true
		tab_button.custom_minimum_size = Vector2(1, 40)
		tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_button.add_theme_font_size_override("font_size", 15)
		tab_button.pressed.connect(_set_help_tab.bind(tab["id"]))
		tab_row.add_child(tab_button)
		help_tab_buttons[tab["id"]] = tab_button

	help_body_label = _make_label("", 18, Color.html("#dfe5ee"))
	help_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_body_label.custom_minimum_size = Vector2(600, 350)
	help_body_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(help_body_label)

	var close_btn = Button.new()
	close_btn.text = "Back"
	close_btn.custom_minimum_size = Vector2(180, 48)
	close_btn.add_theme_font_size_override("font_size", 18)
	close_btn.pressed.connect(func(): _hide_overlay(help_panel))
	_style_button(close_btn, false, Color.html("#4cc9f0"))
	stack.add_child(close_btn)
	_set_help_tab("rules")
	help_panel.hide()

func _build_online_status_panel():
	online_status_panel = ColorRect.new()
	online_status_panel.name = "OnlineStatusPanel"
	online_status_panel.anchor_right = 1.0
	online_status_panel.anchor_bottom = 1.0
	online_status_panel.color = GameSettings.theme_color("overlay")
	online_status_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(online_status_panel)

	var center = CenterContainer.new()
	center.anchor_right = 1.0
	center.anchor_bottom = 1.0
	online_status_panel.add_child(center)

	online_content_panel = PanelContainer.new()
	online_content_panel.custom_minimum_size = Vector2(640, 420)
	_set_panel_theme_meta(online_content_panel, "panel", GameSettings.theme_color("border"), 2, 8)
	center.add_child(online_content_panel)

	var stack = VBoxContainer.new()
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override("separation", 18)
	online_content_panel.add_child(_make_margin_child(stack, 30, 26, 30, 26))

	online_status_label = _make_label("", 22, Color.html("#f7f8fb"))
	online_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	online_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	online_status_label.custom_minimum_size = Vector2(560, 260)
	stack.add_child(online_status_label)

	var close_btn = Button.new()
	close_btn.text = "Back"
	close_btn.custom_minimum_size = Vector2(180, 48)
	close_btn.add_theme_font_size_override("font_size", 18)
	close_btn.pressed.connect(func(): _hide_overlay(online_status_panel))
	_style_button(close_btn, false, Color.html("#4cc9f0"))
	stack.add_child(close_btn)
	online_status_panel.hide()

func _on_settings_applied():
	_apply_theme()
	_refresh_profile_privacy()
	queue_redraw()
	if profile_avatar:
		profile_avatar.queue_redraw()
	if profile_rank_bar:
		profile_rank_bar.queue_redraw()

func _update_responsive_layout():
	if not menu_frame or not left_panel or not detail_panel or not profile_panel:
		return
	menu_frame.anchor_left = 0.0
	menu_frame.anchor_top = 0.0
	menu_frame.anchor_right = 1.0
	menu_frame.anchor_bottom = 1.0
	menu_frame.offset_left = 0.0
	menu_frame.offset_top = 0.0
	menu_frame.offset_right = 0.0
	menu_frame.offset_bottom = 0.0

	var edge = 18.0
	var gap = 18.0
	var sidebar_w = 360.0
	var desktop_detail_w = size.x - edge * 2.0 - gap * 2.0 - sidebar_w * 2.0
	var compact = desktop_detail_w < 520.0 or size.y < 650.0
	if compact:
		var content_w = max(300.0, size.x - edge * 2.0)
		var available_h = max(560.0, size.y - edge * 2.0 - gap * 2.0)
		var menu_h = min(360.0, max(240.0, available_h * 0.34))
		var profile_h = min(260.0, max(180.0, available_h * 0.24))
		var detail_h = max(260.0, available_h - menu_h - profile_h)
		_place_control(left_panel, Vector2(edge, edge), Vector2(content_w, menu_h))
		_place_control(detail_panel, Vector2(edge, edge + menu_h + gap), Vector2(content_w, detail_h))
		_place_control(profile_panel, Vector2(edge, edge + menu_h + gap + detail_h + gap), Vector2(content_w, profile_h))
	else:
		var content_h = size.y - edge * 2.0
		var detail_w = desktop_detail_w
		var profile_x = edge + sidebar_w + gap + detail_w + gap
		_place_control(left_panel, Vector2(edge, edge), Vector2(sidebar_w, content_h))
		_place_control(detail_panel, Vector2(edge + sidebar_w + gap, edge), Vector2(detail_w, content_h))
		_place_control(profile_panel, Vector2(profile_x, edge), Vector2(sidebar_w, content_h))

	if profile_avatar:
		profile_avatar.queue_redraw()
	if profile_rank_bar:
		profile_rank_bar.queue_redraw()

func _play_intro_animation():
	if not left_panel or not detail_panel or not profile_panel:
		return
	if is_instance_valid(intro_tween):
		intro_tween.kill()
	var left_position = left_panel.position
	var detail_position = detail_panel.position
	var profile_position = profile_panel.position
	left_panel.pivot_offset = left_panel.size * 0.5
	detail_panel.pivot_offset = detail_panel.size * 0.5
	profile_panel.pivot_offset = profile_panel.size * 0.5
	left_panel.modulate = Color(1, 1, 1, 0)
	detail_panel.modulate = Color(1, 1, 1, 0)
	profile_panel.modulate = Color(1, 1, 1, 0)
	left_panel.position = left_position + Vector2(-28, 10)
	detail_panel.position = detail_position + Vector2(34, -8)
	profile_panel.position = profile_position + Vector2(28, 10)
	left_panel.scale = Vector2(0.975, 0.975)
	detail_panel.scale = Vector2(0.975, 0.975)
	profile_panel.scale = Vector2(0.975, 0.975)
	for key in accordion_headers.keys():
		var header = accordion_headers[key] as Control
		if header:
			header.modulate = Color(1, 1, 1, 0)
	if start_btn:
		start_btn.modulate = Color(1, 1, 1, 0)
	intro_tween = create_tween()
	intro_tween.set_parallel(true)
	intro_tween.tween_property(left_panel, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro_tween.tween_property(detail_panel, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.06)
	intro_tween.tween_property(profile_panel, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.08)
	intro_tween.tween_property(left_panel, "position", left_position, 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro_tween.tween_property(detail_panel, "position", detail_position, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.03)
	intro_tween.tween_property(profile_panel, "position", profile_position, 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(0.05)
	intro_tween.tween_property(left_panel, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	intro_tween.tween_property(detail_panel, "scale", Vector2.ONE, 0.40).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.04)
	intro_tween.tween_property(profile_panel, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.06)
	var delay = 0.10
	for key in accordion_headers.keys():
		var header = accordion_headers[key] as Control
		if header:
			intro_tween.tween_property(header, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(delay)
			delay += 0.035
	if start_btn:
		intro_tween.tween_property(start_btn, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.18)

func _animate_mode_change():
	if is_instance_valid(mode_tween):
		mode_tween.kill()
	var body = accordion_bodies.get(expanded_section) as Control
	var animated_labels = [mode_kicker_label, mode_title_label, mode_description_label, mode_meta_label, mode_rules_label, mode_status_label]
	for label in animated_labels:
		if label:
			label.modulate = Color(1, 1, 1, 0.38)
	if body:
		body.modulate = Color(1, 1, 1, 0)
	if start_btn:
		start_btn.pivot_offset = start_btn.size * 0.5
		start_btn.scale = Vector2(0.965, 0.965)
	if detail_panel:
		detail_panel.pivot_offset = detail_panel.size * 0.5
		detail_panel.scale = Vector2(0.992, 0.992)
	mode_tween = create_tween()
	mode_tween.set_parallel(true)
	for label in animated_labels:
		if label:
			mode_tween.tween_property(label, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if body:
		mode_tween.tween_property(body, "modulate:a", 1.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if start_btn:
		mode_tween.tween_property(start_btn, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if detail_panel:
		mode_tween.tween_property(detail_panel, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _place_control(control: Control, top_left: Vector2, rect_size: Vector2):
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.offset_left = top_left.x
	control.offset_top = top_left.y
	control.offset_right = top_left.x + rect_size.x
	control.offset_bottom = top_left.y + rect_size.y
	control.custom_minimum_size = rect_size

func _draw_profile_avatar(canvas: Control):
	var area = canvas.size
	if area.x <= 8.0 or area.y <= 8.0:
		return
	var accent = Color.html("#ff5f4f")
	var center = area * 0.5 + Vector2(0, -4)
	var radius = min(area.x, area.y) * 0.36
	var ring_width = max(5.0, radius * 0.12)
	var level_progress = 0.0

	canvas.draw_arc(center, radius, 0.0, TAU, 96, GameSettings.theme_color("border_soft"), ring_width, true)
	if level_progress > 0.0:
		canvas.draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * level_progress, 96, accent, ring_width, true)
	canvas.draw_circle(center, radius - ring_width - 3.0, accent.darkened(0.36))
	canvas.draw_arc(center, radius - ring_width - 3.0, 0.0, TAU, 64, GameSettings.theme_color("panel_hover"), 2.5, true)

	var font = get_theme_default_font()
	var initial_size = int(max(30.0, radius * 0.70))
	canvas.draw_string(font, Vector2(center.x - 32.0, center.y + initial_size * 0.36), "P", HORIZONTAL_ALIGNMENT_CENTER, 64.0, initial_size, GameSettings.theme_color("text"))

	var badge_size = Vector2(64.0, 24.0)
	var badge_rect = Rect2(center + Vector2(-badge_size.x * 0.5, radius - 12.0), badge_size)
	canvas.draw_rect(badge_rect, accent, true)
	canvas.draw_rect(badge_rect, GameSettings.theme_color("panel"), false, 2.0)
	canvas.draw_string(font, Vector2(badge_rect.position.x, badge_rect.position.y + 17.0), "LV 1", HORIZONTAL_ALIGNMENT_CENTER, badge_size.x, 12, Color.html("#ffffff"))

func _draw_rank_progress(canvas: Control):
	var area = canvas.size
	if area.x <= 4.0 or area.y <= 4.0:
		return
	var bar_height = min(10.0, area.y)
	var top = (area.y - bar_height) * 0.5
	var bg_rect = Rect2(0.0, top, area.x, bar_height)
	canvas.draw_rect(bg_rect, GameSettings.theme_color("panel_soft"), true)
	canvas.draw_rect(bg_rect, GameSettings.theme_color("border_soft"), false, 1.0)

func _make_label(text_value: String, font_size: int, font_color: Color) -> Label:
	var label = Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	var theme_role = _theme_role_for_text_color(font_color)
	if theme_role.is_empty():
		label.set_meta("theme_static_color", font_color)
	else:
		label.set_meta("theme_text_role", theme_role)
	_apply_label_theme(label)
	return label

func _make_filter_label(text_value: String) -> Label:
	return _make_label(text_value, 12, Color.html("#96a5b7"))

func _make_filter_row(specs: Array, accent: Color) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for spec in specs:
		var button = Button.new()
		button.text = str(spec["text"])
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(1, 34)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 12)
		var action: Callable = spec["action"]
		button.pressed.connect(action)
		row.add_child(button)
		filter_buttons[str(spec["key"])] = {"button": button, "accent": accent}
	return row

func _make_action_button(text_value: String, action: Callable, accent: Color) -> Button:
	var button = Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(1, 40)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 14)
	button.pressed.connect(action)
	_style_button(button, false, accent)
	return button

func _make_menu_button(text_value: String, action: Callable) -> Button:
	var button = Button.new()
	button.text = text_value
	button.custom_minimum_size = Vector2(1, 40)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(action)
	_style_button(button, false, Color.html("#4cc9f0"))
	return button

func _make_corner_panel(panel_name: String, bg: Color, border: Color) -> PanelContainer:
	var panel = PanelContainer.new()
	panel.name = panel_name
	var panel_role = "panel_alt" if panel_name == "SelectedModeDescription" else "panel"
	_set_panel_theme_meta(panel, panel_role, border, 1, 8)
	return panel

func _make_panel_stack(panel: PanelContainer, separation: int) -> VBoxContainer:
	var margin = _make_margin(18, 16, 18, 16)
	panel.add_child(margin)
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(scroll)
	var stack = VBoxContainer.new()
	stack.add_theme_constant_override("separation", separation)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)
	return stack

func _make_margin(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_bottom", bottom)
	return margin

func _make_margin_child(child: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var margin = _make_margin(left, top, right, bottom)
	margin.add_child(child)
	return margin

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
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _style_button(button: Button, selected: bool, accent: Color):
	button.set_meta("theme_button_accent", accent)
	var normal_bg = GameSettings.theme_color("panel_soft")
	var hover_bg = GameSettings.theme_color("panel_hover")
	var selected_bg = accent.lightened(0.70) if GameSettings.is_light_mode() else accent.darkened(0.58)
	var border = accent if selected else GameSettings.theme_color("border_soft")
	button.button_pressed = selected
	button.add_theme_stylebox_override("normal", _make_style(selected_bg if selected else normal_bg, border, 2 if selected else 1, 8))
	button.add_theme_stylebox_override("hover", _make_style(hover_bg if not selected else selected_bg.lightened(0.08), accent, 2, 8))
	button.add_theme_stylebox_override("pressed", _make_style(selected_bg, accent, 2, 8))
	button.add_theme_stylebox_override("focus", _make_style(selected_bg if selected else normal_bg, accent, 2, 8))
	button.add_theme_color_override("font_color", GameSettings.theme_color("button_text"))
	button.add_theme_color_override("font_hover_color", GameSettings.theme_color("button_hover_text"))
	button.add_theme_color_override("font_pressed_color", GameSettings.theme_color("button_hover_text"))
	button.add_theme_color_override("font_disabled_color", GameSettings.theme_color("disabled_text"))

func _theme_role_for_text_color(font_color: Color) -> String:
	if font_color == Color.html("#f7f8fb") or font_color == Color.html("#f6f3ec") or font_color == Color.html("#dfe5ee"):
		return "text"
	if font_color == Color.html("#d4dce8") or font_color == Color.html("#bac1cf"):
		return "text_muted"
	if font_color == Color.html("#96a5b7"):
		return "text_subtle"
	return ""

func _set_panel_theme_meta(panel: PanelContainer, panel_role: String, border_color: Color, border_width: int, radius: int):
	panel.set_meta("theme_panel_role", panel_role)
	panel.set_meta("theme_panel_border_color", border_color)
	panel.set_meta("theme_panel_border_width", border_width)
	panel.set_meta("theme_panel_radius", radius)
	_apply_panel_theme(panel)

func _apply_panel_theme(panel: PanelContainer):
	var panel_role = str(panel.get_meta("theme_panel_role", "panel"))
	var border_color = panel.get_meta("theme_panel_border_color", GameSettings.theme_color("border"))
	var border_width = int(panel.get_meta("theme_panel_border_width", 1))
	var radius = int(panel.get_meta("theme_panel_radius", 8))
	panel.add_theme_stylebox_override("panel", _make_style(GameSettings.theme_color(panel_role), border_color, border_width, radius))

func _apply_label_theme(label: Label):
	if label.has_meta("theme_text_role"):
		label.add_theme_color_override("font_color", GameSettings.theme_color(str(label.get_meta("theme_text_role"))))
	elif label.has_meta("theme_static_color"):
		label.add_theme_color_override("font_color", label.get_meta("theme_static_color"))

func _apply_theme():
	if help_panel:
		help_panel.color = GameSettings.theme_color("overlay")
	if online_status_panel:
		online_status_panel.color = GameSettings.theme_color("overlay")
	if settings_panel and settings_panel.has_method("_apply_theme"):
		settings_panel._apply_theme()
	_apply_theme_recursive(self)
	update_buttons()
	queue_redraw()

func _apply_theme_recursive(node: Node):
	if node is Label:
		_apply_label_theme(node as Label)
	elif node is PanelContainer and node.has_meta("theme_panel_role"):
		_apply_panel_theme(node as PanelContainer)
	elif node is Button and node.has_meta("theme_button_accent"):
		var button = node as Button
		_style_button(button, button.button_pressed, button.get_meta("theme_button_accent"))
	for child in node.get_children():
		_apply_theme_recursive(child)

func _show_overlay(overlay: CanvasItem, content_panel: Control):
	if not overlay:
		return
	if is_instance_valid(overlay_tween):
		overlay_tween.kill()
	overlay.modulate = Color(1, 1, 1, 0)
	if content_panel:
		var panel_size = content_panel.size if content_panel.size.x > 0.0 and content_panel.size.y > 0.0 else content_panel.custom_minimum_size
		content_panel.pivot_offset = panel_size * 0.5
		content_panel.modulate = Color(1, 1, 1, 0)
		content_panel.scale = Vector2(0.94, 0.94)
	overlay.show()
	overlay_tween = create_tween()
	overlay_tween.set_parallel(true)
	overlay_tween.tween_property(overlay, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if content_panel:
		overlay_tween.tween_property(content_panel, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.03)
		overlay_tween.tween_property(content_panel, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.03)

func _hide_overlay(overlay: CanvasItem):
	if not overlay:
		return
	if is_instance_valid(overlay_tween):
		overlay_tween.kill()
	overlay_tween = create_tween()
	overlay_tween.tween_property(overlay, "modulate:a", 0.0, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	overlay_tween.tween_callback(func():
		overlay.hide()
		overlay.modulate = Color.WHITE
	)

func _set_expanded_section(section_id: String):
	if section_id == "trainer" and not GameSettings.is_ai_enabled():
		section_id = "online"
	var changed = expanded_section != section_id
	expanded_section = section_id
	match expanded_section:
		"local":
			_apply_local_selection()
		"trainer":
			_apply_ai_trainer_selection()
		"online":
			_apply_online_selection()
		"ranked":
			_apply_ranked_selection()
		_:
			_apply_online_selection()
	if changed:
		_animate_mode_change()

func _set_local_players(player_count: int):
	local_players = player_count
	_apply_local_selection()

func _set_local_roster(roster_name: String):
	local_roster = roster_name
	_apply_local_selection()

func _set_local_queue_filter(queue_name: String):
	local_queue = queue_name
	_apply_local_selection()

func _set_trainer_queue(queue_name: String):
	trainer_queue = queue_name
	_apply_ai_trainer_selection()

func _set_trainer_ai_mode(mode_name: String):
	trainer_ai_mode = mode_name
	_apply_ai_trainer_selection()

func _set_online_players(player_count: int):
	online_players = player_count
	_apply_online_selection()

func _set_ranked_players(player_count: int):
	ranked_players = player_count
	_apply_ranked_selection()

func set_difficulty(difficulty_index: int):
	selected_difficulty = difficulty_index
	update_buttons()

func _apply_local_selection():
	selected_mode = _local_mode_index(local_players, local_roster)
	selected_local_queue = local_queue
	update_buttons()

func _apply_ai_trainer_selection():
	selected_mode = 1
	selected_local_queue = trainer_queue
	update_buttons()

func _apply_online_selection():
	var mode_index = _online_mode_index(online_players, "casual")
	if mode_index != -1:
		selected_mode = mode_index
	update_buttons()

func _apply_ranked_selection():
	var mode_index = _online_mode_index(ranked_players, "ranked")
	if mode_index != -1:
		selected_mode = mode_index
	update_buttons()

func _start_local_match():
	_apply_local_selection()
	_start_game()

func _start_ai_trainer_match():
	if not GameSettings.is_ai_enabled():
		return
	_apply_ai_trainer_selection()
	_start_game(true)

func _start_online_match():
	_apply_online_selection()
	_start_game()

func _start_ranked_match():
	_apply_ranked_selection()
	_start_game()

func _start_selected_match():
	match expanded_section:
		"local":
			_start_local_match()
		"trainer":
			_start_ai_trainer_match()
		"online":
			_start_online_match()
		"ranked":
			_start_ranked_match()
		_:
			_start_online_match()

func _open_settings():
	if settings_panel and settings_panel.has_method("show_panel"):
		settings_panel.show_panel()

func _open_help():
	if help_panel:
		_set_help_tab(selected_help_tab)
		_apply_theme()
		_show_overlay(help_panel, help_content_panel)

func _set_help_tab(tab_id: String):
	selected_help_tab = tab_id
	for key in help_tab_buttons.keys():
		var button = help_tab_buttons[key] as Button
		if button:
			_style_button(button, key == selected_help_tab, Color.html("#4cc9f0"))
	if not help_body_label:
		return
	match selected_help_tab:
		"controls":
			help_body_label.text = "Controls\n\nPick a lane, choose its filters, then launch the match.\n\nOn the board, click a piece square to choose the anchor. The anchor square is the part of the piece that follows your mouse.\n\nPlace with left-click staging, double-click, right-click, Enter, or Space. Rotate with R, flip with F, and move the preview with keyboard movement controls."
		"ranked":
			help_body_label.text = "Ranked Rules\n\nRanked matches use chess-style clocks and stricter turn flow.\n\nConfirmed moves cannot be taken back. Ties are resolved by fewest remaining cells, fewest remaining pieces, most cells placed, fastest move time, then earliest final move.\n\nClock pressure, legal-corner placement, and final-square tie-breaks are all active in ranked games."
		"credits":
			help_body_label.text = "Game Credits\n\nCorner Overtake\n\nDesign and development: Weese\n\nBuilt in Godot.\n\nInspired by tactical polyomino placement games, local strategy nights, and fast corner-control puzzles."
		_:
			help_body_label.text = "Rules\n\nPlace each piece so it touches your own color only by a corner.\n\nYour first piece must cover your starting corner. After that, side-touching your own pieces is blocked, but corner-touching keeps you connected.\n\nThe goal is to place as many pieces as possible while blocking opponents and preserving future moves."

func update_buttons():
	var ai_enabled = GameSettings.is_ai_enabled()
	var trainer_section = accordion_sections.get("trainer") as Control
	if trainer_section:
		trainer_section.visible = ai_enabled
	if profile_ai_button:
		profile_ai_button.visible = ai_enabled
	if not ai_enabled and expanded_section == "trainer":
		expanded_section = "online"
		_apply_online_selection()
		return

	for key in accordion_headers.keys():
		var header = accordion_headers[key] as Button
		if header:
			var accent = _section_accent(str(key))
			_style_button(header, str(key) == expanded_section, accent)
	for key in accordion_bodies.keys():
		var body = accordion_bodies[key] as Control
		if body:
			body.visible = str(key) == expanded_section

	_style_filter("local_players_2", local_players == 2)
	_style_filter("local_players_4", local_players == 4)
	_style_filter("local_roster_humans", local_roster == "humans")
	_style_filter("local_roster_bots", local_roster == "bots")
	_style_filter("local_roster_mixed", local_roster == "mixed")
	_style_filter("local_queue_casual", local_queue == "casual")
	_style_filter("local_queue_ranked", local_queue == "ranked")
	_style_filter("trainer_queue_casual", trainer_queue == "casual")
	_style_filter("trainer_queue_ranked", trainer_queue == "ranked")
	_style_filter("trainer_mode_adaptive", trainer_ai_mode == "adaptive")
	_style_filter("trainer_mode_brutal", trainer_ai_mode == "brutal")
	_style_filter("online_players_2", online_players == 2)
	_style_filter("online_players_4", online_players == 4)
	_style_filter("ranked_players_2", ranked_players == 2)
	_style_filter("ranked_players_4", ranked_players == 4)

	for i in range(difficulty_buttons.size()):
		_style_button(difficulty_buttons[i], selected_difficulty == i, Color.html("#ffd23f"))

	_update_mode_description()

func _update_mode_description():
	if not mode_title_label:
		return
	var selected_option = MODE_OPTIONS[selected_mode]
	var is_online = bool(selected_option.get("online", false))
	var is_trainer = expanded_section == "trainer"
	var player_count = int(selected_option["players"])
	var rules_name = str(selected_option["queue"]) if is_online else selected_local_queue
	var ranked = rules_name == "ranked"
	var clock_text = "No clock" if not ranked else RANKED_RULES.describe_time_control(player_count, ranked)
	var roster_text = _roster_label_for_current_selection(selected_option)
	var trainer_mode_label = "Brutal" if trainer_ai_mode == "brutal" else "Adaptive"

	mode_kicker_label.text = _section_name(expanded_section)
	mode_title_label.text = "AI - " + trainer_mode_label if is_trainer else selected_option["name"]
	mode_description_label.text = _description_for_current_selection(selected_option, rules_name, roster_text)
	if is_trainer:
		mode_meta_label.text = "Players: " + str(player_count) + "\nRules: " + _queue_label(rules_name) + "\nRoster: " + roster_text + "\nAI Mode: " + trainer_mode_label + "\nClock: " + clock_text + "\nInput: Drag / Click"
	else:
		mode_meta_label.text = "Players: " + str(player_count) + "\nRules: " + _queue_label(rules_name) + "\nRoster: " + roster_text + "\nClock: " + clock_text + "\nInput: Drag / Click"
	mode_rules_label.text = RANKED_RULES.rules_summary(player_count, ranked) if ranked else "Casual rules keep the same corner-only placement objective without a chess clock. Use the board space, preserve corners, and block future lanes."
	if is_trainer:
		mode_status_label.text = AI_TRAINER.describe_profile("player") + "\nLocal AI disclosure: the profile runs on this machine. When friends-list sharing is available, the newest version can be uploaded so friends can download it and play against it locally."
	elif is_online:
		mode_status_label.text = "Online queue preview. Matchmaking, lobbies, and ranked records still need a server backend before this can launch."
	else:
		mode_status_label.text = "Ready to start locally with the selected humans, bots, rules, and difficulty."
	match expanded_section:
		"local":
			start_btn.text = "Start Local"
		"trainer":
			start_btn.text = "Start AI"
		"online":
			start_btn.text = "Find Casual"
		"ranked":
			start_btn.text = "Find Ranked"
		_:
			start_btn.text = "Find Casual"
	_style_button(start_btn, false, _section_accent(expanded_section))

func _style_filter(key: String, selected: bool):
	if not filter_buttons.has(key):
		return
	var data = filter_buttons[key]
	var button = data["button"] as Button
	if button:
		var accent: Color = data["accent"]
		_style_button(button, selected, accent)

func _section_accent(section_id: String) -> Color:
	match section_id:
		"local":
			return Color.html("#46ff96")
		"trainer":
			return Color.html("#ff9f45")
		"ranked":
			return Color.html("#ffd23f")
		_:
			return Color.html("#4cc9f0")

func _section_name(section_id: String) -> String:
	match section_id:
		"local":
			return "LOCAL"
		"online":
			return "ONLINE"
		"trainer":
			return "AI"
		"ranked":
			return "RANKED"
		_:
			return "ONLINE"

func _description_for_current_selection(selected_option: Dictionary, rules_name: String, roster_text: String) -> String:
	var player_count = int(selected_option["players"])
	match expanded_section:
		"local":
			return "Start an immediate local " + _player_format(player_count) + " match with " + roster_text.to_lower() + ". Ranked Rules can be used locally when you want clock pressure and stricter tie-breaks."
		"trainer":
			if trainer_ai_mode == "brutal":
				return "Play a local 1v1 against the trainer's brutal mode. It still learns your style, but it picks from the strongest tactical moves for players who want a serious challenge."
			return "Play a local 1v1 against an adaptive bot that records your human moves, copies your style over time, and slowly tightens its move choices without becoming perfect."
		"online":
			return "Prepare a casual online " + _player_format(player_count) + " queue. The mode is represented in the menu now, but it still needs the online backend before it can start a live match."
		"ranked":
			return "Prepare a ranked " + _player_format(player_count) + " queue with clocks, final-square pressure, and ranked tie-breaks. The backend is still required for real matchmaking."
		_:
			return "Prepare a casual online " + _player_format(player_count) + " queue. The mode is represented in the menu now, but it still needs the online backend before it can start a live match."

func _roster_label_for_current_selection(selected_option: Dictionary) -> String:
	if expanded_section == "trainer":
		return "You + learning bot"
	if bool(selected_option.get("online", false)):
		return "Online players"
	match local_roster:
		"humans":
			return "Humans"
		"mixed":
			return "Humans + bots"
		_:
			return "Player + bots"

func _player_format(player_count: int) -> String:
	if player_count == 4:
		return "1v1v1v1"
	return "1v1"

func _start_game(use_ai_trainer: bool = false):
	var selected_option = MODE_OPTIONS[selected_mode]
	if bool(selected_option.get("online", false)):
		_show_online_status(selected_option)
		return
	var game_scene = load(GAME_SCENE_PATH).instantiate()
	var player_count = int(selected_option["players"])
	var bot_config = selected_option["bots"]
	var ranked = selected_local_queue == "ranked"
	game_scene.num_players = player_count
	game_scene.bot_players = []
	game_scene.bot_difficulty = []
	game_scene.match_ranked = ranked
	game_scene.match_queue = selected_local_queue
	game_scene.match_timer_enabled = ranked
	game_scene.match_mode_name = "AI" if use_ai_trainer else selected_option["name"]
	game_scene.match_time_control = RANKED_RULES.time_control_for(player_count, ranked)
	game_scene.ai_trainer_enabled = use_ai_trainer
	game_scene.ai_trainer_profile_id = "player"
	game_scene.ai_trainer_brutal = use_ai_trainer and trainer_ai_mode == "brutal"
	for i in range(player_count):
		var is_bot = bool(bot_config[i])
		game_scene.bot_players.append(is_bot)
		var difficulty = selected_difficulty
		if use_ai_trainer and is_bot and trainer_ai_mode == "brutal":
			difficulty = 3
		game_scene.bot_difficulty.append(difficulty if is_bot else 0)
	var old_scene = get_tree().current_scene
	get_tree().root.add_child(game_scene)
	get_tree().current_scene = game_scene
	if old_scene:
		old_scene.queue_free()

func _show_online_status(selected_option: Dictionary):
	if not online_status_panel:
		return
	var queue_name = _queue_label(str(selected_option["queue"]))
	var players = int(selected_option["players"])
	var is_ranked = str(selected_option["queue"]) == "ranked"
	online_status_label.text = selected_option["name"] + "\n\nQueue: " + queue_name + "\nPlayers: " + str(players) + "\n\n" + RANKED_RULES.rules_summary(players, is_ranked) + "\n\nOnline matchmaking, lobbies, and ranked records need a server backend before this mode can launch."
	_apply_theme()
	_show_overlay(online_status_panel, online_content_panel)

func _local_mode_index(player_count: int, roster_name: String) -> int:
	if player_count == 2:
		if roster_name == "humans":
			return 0
		return 1
	if roster_name == "humans":
		return 4
	if roster_name == "mixed":
		return 6
	return 5

func _online_mode_index(player_count: int, queue_name: String) -> int:
	for i in range(MODE_OPTIONS.size()):
		var option = MODE_OPTIONS[i]
		if bool(option.get("online", false)) and int(option["players"]) == player_count and str(option["queue"]) == queue_name:
			return i
	return -1

func _queue_label(queue_name: String) -> String:
	if queue_name == "ranked":
		return "Ranked"
	return "Casual"

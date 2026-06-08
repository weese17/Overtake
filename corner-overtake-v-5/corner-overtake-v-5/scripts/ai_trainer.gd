extends RefCounted

const CONFIG_PATH = "user://ai_trainer.cfg"
const FEATURE_KEYS = ["size", "blocks", "corner_links", "edge", "center", "space"]

const DEFAULT_PROFILE = {
	"moves": 0,
	"skill": 0.12,
	"avg_size": 0.0,
	"avg_blocks": 0.0,
	"avg_corner_links": 0.0,
	"avg_edge": 0.0,
	"avg_center": 0.0,
	"avg_space": 0.0,
}

static func load_profile(profile_id: String = "player") -> Dictionary:
	var config = ConfigFile.new()
	config.load(CONFIG_PATH)
	var section = _section_name(profile_id)
	var profile = DEFAULT_PROFILE.duplicate(true)
	for key in profile.keys():
		profile[key] = config.get_value(section, key, profile[key])
	return profile

static func save_profile(profile_id: String, profile: Dictionary):
	var config = ConfigFile.new()
	config.load(CONFIG_PATH)
	var section = _section_name(profile_id)
	for key in DEFAULT_PROFILE.keys():
		config.set_value(section, key, profile.get(key, DEFAULT_PROFILE[key]))
	config.save(CONFIG_PATH)

static func reset_profile(profile_id: String = "player"):
	save_profile(profile_id, DEFAULT_PROFILE.duplicate(true))

static func record_move(profile_id: String, features: Dictionary):
	var profile = load_profile(profile_id)
	var moves = int(profile.get("moves", 0))
	var sample_size = min(float(moves + 1), 80.0)
	var alpha = 1.0 / sample_size
	for feature_key in FEATURE_KEYS:
		var avg_key = "avg_" + feature_key
		var old_value = float(profile.get(avg_key, 0.0))
		var new_value = float(features.get(feature_key, 0.0))
		profile[avg_key] = lerp(old_value, new_value, alpha)
	profile["moves"] = moves + 1
	profile["skill"] = adaptive_strength(profile)
	save_profile(profile_id, profile)

static func score_style_fit(profile: Dictionary, features: Dictionary) -> float:
	var strength = adaptive_strength(profile)
	var tactical = 0.0
	tactical += float(features.get("size", 0.0)) * 8.0
	tactical += float(features.get("blocks", 0.0)) * 5.5
	tactical += float(features.get("corner_links", 0.0)) * 4.5
	tactical += float(features.get("space", 0.0)) * 2.0
	tactical += float(features.get("edge", 0.0)) * 1.5
	tactical += float(features.get("center", 0.0)) * 4.0

	var style_fit = 0.0
	style_fit += max(0.0, 26.0 - abs(float(features.get("size", 0.0)) - float(profile.get("avg_size", 0.0))) * 6.0)
	style_fit += max(0.0, 22.0 - abs(float(features.get("blocks", 0.0)) - float(profile.get("avg_blocks", 0.0))) * 5.0)
	style_fit += max(0.0, 22.0 - abs(float(features.get("corner_links", 0.0)) - float(profile.get("avg_corner_links", 0.0))) * 5.0)
	style_fit += max(0.0, 18.0 - abs(float(features.get("edge", 0.0)) - float(profile.get("avg_edge", 0.0))) * 4.0)
	style_fit += max(0.0, 18.0 - abs(float(features.get("center", 0.0)) - float(profile.get("avg_center", 0.0))) * 4.0)
	style_fit += max(0.0, 18.0 - abs(float(features.get("space", 0.0)) - float(profile.get("avg_space", 0.0))) * 3.0)

	return tactical * strength + style_fit * (1.0 - strength)

static func score_brutal_fit(profile: Dictionary, features: Dictionary) -> float:
	var tactical = 0.0
	tactical += float(features.get("size", 0.0)) * 13.0
	tactical += float(features.get("blocks", 0.0)) * 9.0
	tactical += float(features.get("corner_links", 0.0)) * 7.0
	tactical += float(features.get("space", 0.0)) * 5.0
	tactical += float(features.get("center", 0.0)) * 6.0
	tactical += float(features.get("edge", 0.0)) * 2.0
	return tactical + score_style_fit(profile, features) + adaptive_strength(profile) * 30.0

static func adaptive_strength(profile: Dictionary) -> float:
	var moves = float(profile.get("moves", 0))
	return clamp(0.12 + moves / 120.0, 0.12, 0.82)

static func pick_window(profile: Dictionary, total_choices: int) -> int:
	if total_choices <= 1:
		return 1
	var strength = adaptive_strength(profile)
	var fraction = lerp(0.62, 0.14, strength)
	var window = int(ceil(float(total_choices) * fraction))
	var minimum_window = 2 if total_choices > 2 else 1
	return min(total_choices, max(minimum_window, window))

static func brutal_pick_window(total_choices: int) -> int:
	if total_choices <= 2:
		return 1
	return min(total_choices, 2)

static func describe_profile(profile_id: String = "player") -> String:
	var profile = load_profile(profile_id)
	var moves = int(profile.get("moves", 0))
	var strength = int(round(adaptive_strength(profile) * 100.0))
	return "Learned moves: " + str(moves) + "\nAdaptive strength: " + str(strength) + "%"

static func _section_name(profile_id: String) -> String:
	return "profile_" + profile_id

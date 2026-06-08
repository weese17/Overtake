extends RefCounted

const DEFAULT_RATING = 1200

const TIME_CONTROLS = {
	"ranked_1v1": {"base_seconds": 600, "increment_seconds": 5},
	"ranked_4p": {"base_seconds": 720, "increment_seconds": 3},
	"casual_1v1": {"base_seconds": 900, "increment_seconds": 5},
	"casual_4p": {"base_seconds": 900, "increment_seconds": 3},
}

static func expected_score(player_rating: float, opponent_rating: float) -> float:
	return 1.0 / (1.0 + pow(10.0, (opponent_rating - player_rating) / 400.0))

static func k_factor(games_played: int, rating: int) -> int:
	if games_played < 30:
		return 40
	if rating >= 2000:
		return 16
	return 24

static func new_rating(player_rating: int, opponent_rating: int, actual_score: float, games_played: int) -> int:
	var expected = expected_score(float(player_rating), float(opponent_rating))
	var updated = float(player_rating) + float(k_factor(games_played, player_rating)) * (actual_score - expected)
	return max(100, int(round(updated)))

static func multiplayer_rating_delta(player_rating: int, opponents: Array, placement: int, games_played: int) -> int:
	var total_delta = 0.0
	var k = float(k_factor(games_played, player_rating))
	for opponent in opponents:
		var opponent_rating = int(opponent["rating"])
		var opponent_placement = int(opponent["placement"])
		var actual = 0.5
		if placement < opponent_placement:
			actual = 1.0
		elif placement > opponent_placement:
			actual = 0.0
		total_delta += k * (actual - expected_score(float(player_rating), float(opponent_rating)))
	return int(round(total_delta / max(1, opponents.size())))

static func sort_ranked_results(a: Dictionary, b: Dictionary) -> bool:
	if int(a["remaining_cells"]) != int(b["remaining_cells"]):
		return int(a["remaining_cells"]) < int(b["remaining_cells"])
	if int(a["remaining_pieces"]) != int(b["remaining_pieces"]):
		return int(a["remaining_pieces"]) < int(b["remaining_pieces"])
	if int(a["placed_cells"]) != int(b["placed_cells"]):
		return int(a["placed_cells"]) > int(b["placed_cells"])
	if float(a["move_time_ms"]) != float(b["move_time_ms"]):
		return float(a["move_time_ms"]) < float(b["move_time_ms"])
	if int(a["last_turn"]) != int(b["last_turn"]):
		return int(a["last_turn"]) < int(b["last_turn"])
	return int(a["player"]) < int(b["player"])

static func time_control_for(players: int, ranked: bool) -> Dictionary:
	if ranked and players >= 4:
		return TIME_CONTROLS["ranked_4p"]
	if ranked:
		return TIME_CONTROLS["ranked_1v1"]
	if players >= 4:
		return TIME_CONTROLS["casual_4p"]
	return TIME_CONTROLS["casual_1v1"]

static func describe_time_control(players: int, ranked: bool) -> String:
	var control = time_control_for(players, ranked)
	var base_minutes = int(int(control["base_seconds"]) / 60)
	return str(base_minutes) + "+" + str(control["increment_seconds"])

static func rules_summary(players: int, ranked: bool) -> String:
	var queue_name = "Ranked" if ranked else "Casual"
	var text = queue_name + " rules\n"
	text += "Timer: " + describe_time_control(players, ranked) + "\n"
	text += "Tie-breaks: remaining cells, remaining pieces, cells placed, move time, earliest final move."
	if ranked:
		text += "\nRating: chess-style Elo from match result; efficiency stats only break ties."
	return text

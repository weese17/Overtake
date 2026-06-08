extends Control

var game_state: Node

func _ready():
	mouse_filter = Control.MOUSE_FILTER_STOP
	game_state = get_parent()
	game_state.turn_changed.connect(_on_turn_changed)
	game_state.board_changed.connect(_on_board_changed)

func _on_turn_changed(_player_index: int):
	var content = $ScrollContainer/TrayContent
	if content:
		content.queue_redraw()

func _on_board_changed():
	var content = $ScrollContainer/TrayContent
	if content:
		content.queue_redraw()

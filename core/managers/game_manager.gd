extends Node

#region Scene Management
func change_scene(scene_path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(scene_path)
#endregion


#region Save / Load File
func has_save_file() -> bool:
	return false
#endregion


# GLOBAL STATE VARIABLES
var current_turn: int = 1
var current_player_index: int = 0
# var players: Array[PlayerData]


func start_game() -> void:
	# TODO: Load Game Data, Player Info, World Info
	current_turn = 1
	begin_turn()


func end_turn() -> void:
	print("End Turn Processing")
	current_turn += 1
	begin_turn()


func begin_turn() -> void:
	print("Starting Turn ", current_turn)
	EventBus.turn_started.emit()


func next_player() -> void:
	pass

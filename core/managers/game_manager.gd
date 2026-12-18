extends Node

#region Scene Management
const MAIN_GAME_SCENE_PATH: String = "res://core/main/main.tscn"
const MAIN_MENU_SCENE_PATH: String = "res://features/main_menu/main_menu.tscn"
const SAVE_LIST_SCENE_PATH: String = "res://features/main_menu/save_list_screen.tscn"

func change_scene(scene_path: String) -> void:
	get_tree().change_scene_to_file.call_deferred(scene_path)
#endregion


#region Save / Load File
var pending_save: Dictionary

func has_save_file() -> bool:
	return SaveService.has_any_save()


func new_game() -> void:
	pending_save = {}
	change_scene(MAIN_GAME_SCENE_PATH)


# Reads the slot and reloads the game scene, which consumes pending_save in
# Main._init_game(). Returns false (and changes nothing) if the save can't be read.
func load_game(slot: String) -> bool:
	var save_data: Dictionary = SaveService.read_save(slot)
	if save_data.is_empty():
		push_error("GameManager.load_game: could not read save '%s'" % slot)
		return false
	pending_save = save_data
	change_scene(MAIN_GAME_SCENE_PATH)
	return true


# Hands the pending save to the caller exactly once.
func take_pending_save() -> Dictionary:
	var result: Dictionary = pending_save
	pending_save = {}
	return result

#endregion

#region Game StateW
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


func to_save_dict() -> Dictionary:
	return {
		"current_turn": current_turn,
		"current_player_index": current_player_index
	}


# Restores turn state WITHOUT emitting turn_started, so units keep the
# movement they had when the game was saved.
func load_from_dict(saved: Dictionary) -> bool:
	if not saved.get("current_turn") is int or not saved.get("current_player_index") is int:
		push_error("GameManager.load_from_dict: missing or invalid turn data")
		return false
	var turn: int = saved["current_turn"]
	var player_index: int = saved["current_player_index"]
	if turn < 1 or player_index < 0:
		push_error("GameManager.load_from_dict: invalid turn %d or player index %d" % [turn, player_index])
		return false
	current_turn = turn
	current_player_index = player_index
	print("Loaded game at turn ", current_turn)
	return true
#endregion

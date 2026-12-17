extends Control

@onready var new_game_button: Button = $CenterContainer/MenuPanel/MenuContainer/NewGameButton
@onready var load_game_button: Button = $CenterContainer/MenuPanel/MenuContainer/LoadGameButton
@onready var settings_button: Button = $CenterContainer/MenuPanel/MenuContainer/SettingButton
@onready var quit_button: Button = $CenterContainer/MenuPanel/MenuContainer/ExitButton

const MAIN_GAME_SCENE_PATH: String = "res://core/main/main.tscn"

func _ready() -> void:
	new_game_button.pressed.connect(_on_new_game_pressed)
	load_game_button.pressed.connect(_on_load_game_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	
	load_game_button.disabled = !GameManager.has_save_file()


func _on_new_game_pressed() -> void:
	GameManager.change_scene(MAIN_GAME_SCENE_PATH)


func _on_load_game_pressed() -> void:
	print("Load Game selected")


func _on_settings_pressed() -> void:
	print("Settings selected")


func _on_quit_pressed() -> void:
	get_tree().quit()

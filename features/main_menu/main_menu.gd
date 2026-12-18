extends Control

@onready var new_game_button: Button = $CenterContainer/MenuPanel/MenuContainer/NewGameButton
@onready var load_game_button: Button = $CenterContainer/MenuPanel/MenuContainer/LoadGameButton
@onready var settings_button: Button = $CenterContainer/MenuPanel/MenuContainer/SettingButton
@onready var quit_button: Button = $CenterContainer/MenuPanel/MenuContainer/ExitButton


func _ready() -> void:
	new_game_button.pressed.connect(_on_new_game_pressed)
	load_game_button.pressed.connect(_on_load_game_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	
	load_game_button.disabled = !GameManager.has_save_file()


func _on_new_game_pressed() -> void:
	GameManager.new_game()


func _on_load_game_pressed() -> void:
	var slot: String = SaveService.get_most_recent_slot()
	if slot.is_empty() or not GameManager.load_game(slot):
		push_warning("Load Game: no readable save found")

func _on_settings_pressed() -> void:
	print("Settings selected")


func _on_quit_pressed() -> void:
	get_tree().quit()

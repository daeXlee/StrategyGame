extends Node2D

@onready var world_system := $WorldSystem
@onready var unit_system := $UnitSystem
@onready var non_tile_world := $"3DWorldSystem"

@export var world_width: int = 40
@export var world_height: int = 30

const SCOUT_DATA: UnitData = preload("res://features/unit_system/resources/units/scout.tres")

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_init_game()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		handle_mouse_motion(get_local_mouse_position())
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			handle_tile_clicked(get_local_mouse_position())
		elif event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
			handle_middle_click(get_local_mouse_position())

func _init_game() -> void:
	# TODO: Setup DI, Initialize Systems
	world_system.initialize_world(world_width, world_height)
	non_tile_world.initialize()


func handle_mouse_motion(local: Vector2) -> void:
	world_system.update_hover(local)


func handle_tile_clicked(local: Vector2) -> void:
	if not world_system.has_tile_at(local):
		return
	
	world_system.set_select(local)


func handle_middle_click(local: Vector2) -> void:
	if not world_system.has_tile_at(local):
		print("Cannot Spawn Unit: Not Tile")
	
	var tile_id: int = world_system.local_to_tile(local)
	
	if unit_system.get_unit_at(tile_id):
		print("Cannot Spawn Unit: Tile Already Has Unit")
	
	print("Attempting to spawn unit at: ", local)
	unit_system.spawn_unit(SCOUT_DATA, 0, tile_id, world_system.tile_to_local(tile_id))

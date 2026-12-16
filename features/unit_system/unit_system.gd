class_name UnitSystem
extends Node2D


signal unit_spawned(unit: Unit)
signal unit_moved(unit: Unit, path: PackedInt64Array)  # path[0] is the start tile

signal unit_removed(unit_id: int)
signal unit_position_updated(unit: Unit)
signal unit_health_changed(unit: Unit)


@onready var unit_manager: UnitManager = $UnitManager

var movement: UnitMovement
var next_unit_id: int = 1


func _ready() -> void:
	movement = UnitMovement.new(unit_manager)
	EventBus.turn_started.connect(_on_turn_started)


func spawn_unit(data: UnitData, owner_id: int, tile_id: int) -> Unit:
	if data == null or data.visual_scene == null:
		push_error("UnitData or visual_scene is missing")
		return null
	
	if unit_manager.get_unit_at(tile_id):
		return null
	
	var unit := data.visual_scene.instantiate() as Unit
	unit.initialize(next_unit_id, data, owner_id, tile_id)
	print("Unit Created: ", unit.unit_data.unit_name)
	next_unit_id += 1
	
	unit_manager.add_unit(unit)
	unit_spawned.emit(unit)
	
	return unit


func get_unit_at(tile_id: int) -> Unit:
	return unit_manager.get_unit_at(tile_id)


func get_reachable_steps(unit: Unit, route: PackedInt64Array) -> int:
	return movement.get_reachable_steps(unit, route)


# Moves the unit along as much of the route as its movement allows.
# Returns the tiles walked, or an empty array if it could not move.
func move_unit_along_path(unit: Unit, route: PackedInt64Array) -> PackedInt64Array:
	var walked: PackedInt64Array = movement.move_unit(unit, route)
	if not walked.is_empty():
		unit_moved.emit(unit, walked)
	return walked


func _on_turn_started() -> void:
	for unit in unit_manager.get_all_units():
		unit.start_turn()

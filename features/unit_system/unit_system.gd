class_name UnitSystem
extends Node2D


signal unit_spawned(unit: Unit)
signal unit_removed(unit_id: int)
signal unit_position_updated(unit: Unit)
signal unit_health_changed(unit: Unit)


@onready var unit_manager: UnitManager = $UnitManager
@onready var unit_renderer: UnitRenderer = $UnitRenderer

var next_unit_id: int = 1


func spawn_unit(data: UnitData, owner_id: int, tile_id: int, world_position: Vector2) -> Unit:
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
	unit_renderer.create_unit_visual(unit)
	unit_renderer.update_unit_position(unit, world_position)
	
	unit_spawned.emit(unit)
	
	return unit


func get_unit_at(tile_id: int) -> Unit:
	return unit_manager.get_unit_at(tile_id)

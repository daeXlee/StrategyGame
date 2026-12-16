class_name UnitManager
extends Node


var units_by_id: Dictionary[int, Unit] = {}
var units_by_tile: Dictionary[int, Unit] = {}  # TileID, Unit


func add_unit(unit: Unit) -> void:
	units_by_id[unit.unit_id] = unit
	units_by_tile[unit.tile_id] = unit


func remove_unit(unit: Unit) -> void:
	units_by_id.erase(unit.unit_id)
	units_by_tile.erase(unit.tile_id)


func get_unit(unit_id: int) -> Unit:
	if units_by_id.has(unit_id):
		return units_by_id[unit_id]
	return null


func get_unit_at(tile_id: int) -> Unit:
	if units_by_tile.has(tile_id):
		return units_by_tile[tile_id]
	return null


func get_all_units() -> Array[Unit]:
	return units_by_id.values()


func move_unit(unit: Unit, new_tile: int) -> bool:
	var occupant: Unit = units_by_tile.get(new_tile)
	if occupant != null and occupant != unit:
		push_error("UnitManager.move_unit: tile %d is occupied" % new_tile)
		return false
	
	units_by_tile.erase(unit.tile_id)
	unit.tile_id = new_tile
	units_by_tile[new_tile] = unit
	return true

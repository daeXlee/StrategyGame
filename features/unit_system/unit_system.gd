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


func get_all_units() -> Array[Unit]:
	return unit_manager.get_all_units()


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


#region Save/Load
func to_save_dict() -> Dictionary:
	var saved_units: Array = []
	for unit: Unit in unit_manager.get_all_units():
		saved_units.append(unit.to_save_dict())
	return {
		"next_unit_id": next_unit_id,
		"units": saved_units,
	}


# Only valid on an empty UnitSystem (a freshly loaded scene). All-or-nothing:
# on any invalid entry nothing is registered and false is returned.
# The caller must add each unit in get_all_units() to the globe afterwards,
# exactly as it does after spawn_unit().
func load_from_dict(saved: Dictionary, tile_count: int) -> bool:
	if not unit_manager.get_all_units().is_empty():
		push_error("UnitSystem.load_from_dict: can only load into an empty UnitSystem")
		return false

	var saved_units: Variant = saved.get("units")
	if not saved_units is Array:
		push_error("UnitSystem.load_from_dict: missing 'units' array")
		return false

	var restored: Array[Unit] = []
	var seen_ids: Dictionary = {}
	var seen_tiles: Dictionary = {}
	var highest_id: int = 0
	var failed: bool = false

	for entry: Variant in saved_units:
		var unit: Unit = _unit_from_save_dict(entry, tile_count)
		if unit == null:
			failed = true
			break
		if seen_ids.has(unit.unit_id) or seen_tiles.has(unit.tile_id):
			push_error("UnitSystem.load_from_dict: duplicate unit id %d or tile %d" % [
				unit.unit_id, unit.tile_id
			])
			unit.free()
			failed = true
			break
		seen_ids[unit.unit_id] = true
		seen_tiles[unit.tile_id] = true
		highest_id = maxi(highest_id, unit.unit_id)
		restored.append(unit)

	if failed:
		# Nodes are not in the tree yet, so they can be freed immediately.
		for unit in restored:
			unit.free()
		return false

	for unit in restored:
		unit_manager.add_unit(unit)
		unit_spawned.emit(unit)
	next_unit_id = maxi(int(saved.get("next_unit_id", 1)), highest_id + 1)
	return true


func _unit_from_save_dict(entry: Variant, tile_count: int) -> Unit:
	if not entry is Dictionary:
		push_error("UnitSystem.load_from_dict: unit entry is not a Dictionary")
		return null
	var fields: Dictionary = entry

	for key: String in ["unit_id", "owner_id", "tile_id", "current_health", "remaining_movement"]:
		if not fields.get(key) is int:
			push_error("UnitSystem.load_from_dict: unit entry has missing or invalid '%s'" % key)
			return null
	if not fields.get("unit_type") is String:
		push_error("UnitSystem.load_from_dict: unit entry has missing or invalid 'unit_type'")
		return null

	var id: int = fields["unit_id"]
	var tile: int = fields["tile_id"]
	var unit_type: String = fields["unit_type"]
	if id < 1 or tile < 0 or tile >= tile_count:
		push_error("UnitSystem.load_from_dict: unit %d has invalid id or tile %d" % [id, tile])
		return null

	var data: UnitData = UnitResourceRegistry.get_unit_data(unit_type)
	if data == null or data.visual_scene == null:
		push_error("UnitSystem.load_from_dict: unknown unit type '%s'" % unit_type)
		return null

	var unit := data.visual_scene.instantiate() as Unit
	if unit == null:
		push_error("UnitSystem.load_from_dict: visual_scene of '%s' is not a Unit" % unit_type)
		return null

	unit.initialize(id, data, fields["owner_id"], tile)
	unit.restore_state(fields["current_health"], fields["remaining_movement"])
	return unit
#endregion

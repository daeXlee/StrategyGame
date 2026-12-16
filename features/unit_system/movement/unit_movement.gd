class_name UnitMovement
extends RefCounted

# Movement rules. Pure logic: no nodes, no rendering, no screen coordinates.

var unit_manager: UnitManager


func _init(manager: UnitManager) -> void:
	unit_manager = manager


# route[0] is the unit's own tile, so route[n] is reached after n steps.
# Every step costs 1 for now. When terrain costs arrive, replace the step
# count with an accumulated cost.
# Units can be passed through, but the unit may not STOP on an occupied tile,
# so we back off to the last free tile within range.
func get_reachable_steps(unit: Unit, route: PackedInt64Array) -> int:
	var max_steps: int = mini(route.size() - 1, unit.remaining_movement)
	for steps in range(max_steps, 0, -1):
		if unit_manager.get_unit_at(int(route[steps])) == null:
			return steps
	return 0


# Executes the reachable part of the route: updates occupancy and spends
# movement. Returns the tiles actually walked (walked[0] is the start tile),
# or an empty array if the unit could not move.
func move_unit(unit: Unit, route: PackedInt64Array) -> PackedInt64Array:
	if route.size() < 2 or int(route[0]) != unit.tile_id:
		return PackedInt64Array()

	var steps: int = get_reachable_steps(unit, route)
	if steps <= 0:
		return PackedInt64Array()

	var walked: PackedInt64Array = route.slice(0, steps + 1)
	if not unit_manager.move_unit(unit, int(walked[steps])):
		return PackedInt64Array()

	unit.remaining_movement -= steps
	return walked

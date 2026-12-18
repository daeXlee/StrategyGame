class_name Unit
extends Node2D

@onready var selection_indicator: Node2D = $SelectionIndicator

var unit_data: UnitData
var unit_id: int
var owner_id: int
var tile_id: int
var current_health: int
var remaining_movement: int


func initialize(
	id: int,
	data: UnitData,
	player_id: int,
	tile: int
) -> void:
	name = "ID_%d_Owner_%d" % [id, player_id]
	unit_id = id
	unit_data = data
	owner_id = player_id
	tile_id = tile
	current_health = data.max_health
	remaining_movement = data.movement_range


func get_size() -> Vector2:
	var bounds: CollisionShape2D = get_node("Bounds/CollisionShape")
	if bounds.shape is RectangleShape2D:
		return bounds.shape.size
	return Vector2.ZERO


func set_selected(value: bool) -> void:
	selection_indicator.visible = value


func start_turn() -> void:
	remaining_movement = unit_data.movement_range


# Overrides the defaults set by initialize(). Called when loading a save.
func restore_state(health: int, movement: int) -> void:
	current_health = clampi(health, 0, unit_data.max_health)
	remaining_movement = clampi(movement, 0, unit_data.movement_range)


func to_save_dict() -> Dictionary:
	return {
		"unit_id": unit_id,
		"unit_type": unit_data.unit_name,
		"owner_id": owner_id,
		"tile_id": tile_id,
		"current_health": current_health,
		"remaining_movement": remaining_movement,
	}

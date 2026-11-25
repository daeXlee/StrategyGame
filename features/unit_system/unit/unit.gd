class_name Unit
extends Node2D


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
	unit_id = id
	unit_data = data
	owner_id = player_id
	tile_id = tile
	current_health = data.max_health
	remaining_movement = data.movement_range

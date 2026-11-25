class_name HexTileData
extends RefCounted


var map_coord: Vector2i
var terrain_type: int = 0
var movement_cost: float = 1.0
var is_passable: bool = true


func _init(map_coord, terrain_type: int = 0, movement_cost: float = 1.0, is_passable: bool = true) -> void:
	self.map_coord = map_coord
	self.terrain_type = terrain_type
	self.movement_cost = movement_cost
	self.is_passable = is_passable

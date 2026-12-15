class_name WorldManager
extends Node

@onready var game_map: HexagonTileMapLayer = %TerrainLayer  # Terrain is the main game map layer

var width: int
var height: int
var tiles: Dictionary[Vector2i, HexTileData] = {}
var hovered_tile: Vector2i = Vector2i(-9999, -9999)
var selected_tile: HexTileData = null


func generate_world(width: int, height: int) -> Array[Vector2i]:
	if width <= 0 or height <= 0:
		push_error("Generate World: Invalid Dimensions (%d x %d)" % [width, height])
	self.width = width
	self.height = height
	
	tiles.clear()
	
	for y in range(self.height):
		for x in range(width):
			var coord = Vector2i(x, y)
			var tile = HexTileData.new(coord)
			tiles[coord] = tile
	return tiles.keys()


func local_to_tile(local: Vector2) -> int:
	return game_map.pathfinding_get_point_id(game_map.local_to_map(local))


func tile_to_local(tile_id: int) -> Vector2:
	return game_map.astar.get_point_position(tile_id)


func has_tile(tile_coord: Vector2i) -> bool:
	return tiles.has(tile_coord)


func set_hover(tile_coord: Vector2i) -> void:
	if tile_coord != hovered_tile:
		hovered_tile = tile_coord


func remove_hover() -> void:
	hovered_tile = Vector2i(-9999, -9999)


func set_select(tile_coord: Vector2i) -> void:
	if tiles.has(tile_coord):
		var tile = tiles[tile_coord]
		
		if selected_tile == tile:
			selected_tile = null
		else:
			selected_tile = tile


func clear_select() -> void:
	selected_tile = null

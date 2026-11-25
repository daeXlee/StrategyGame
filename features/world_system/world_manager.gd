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






















enum InteractionMode {
	DEFAULT,
	MOVEMENT,
	ATTACK
}

var map: HexMapData
var hovering_tile: Vector2i = Vector2i(-9999, -9999)
var current_mode: InteractionMode = InteractionMode.DEFAULT
var selected_unit: Unit = null

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	EventBus.turn_started.connect(_on_turn_started)
	EventBus.unit_moved.connect(_on_unit_moved)


func set_world(map_data: HexMapData) -> void:
	map = map_data
	selected_tile = null
	selected_unit = null
	current_mode = InteractionMode.DEFAULT
	# TODO: other state initialization
	
	EventBus.world_loaded.emit()


func hover_tile(coord: Vector2i) -> void:
	if coord.distance_squared_to(hovering_tile) != 0:
		hovering_tile = coord
		EventBus.hovering_changed.emit(coord)


func select_tile(coord: Vector2i) -> void:
	if map.tiles.has(coord):
		var tile = map.tiles[coord]

		if selected_tile == tile:
			selected_tile = null
			EventBus.tile_deselected.emit()
		else:
			selected_tile = tile
			EventBus.tile_selected.emit(selected_tile.coord)


func select_unit(unit: Unit) -> void:
	if selected_unit == unit:
		selected_unit = null
	else:
		selected_unit = unit
	
	EventBus.unit_selection_changed.emit(selected_unit)


func enter_movement_mode() -> void:
	if selected_unit == null:
		return
	current_mode = InteractionMode.MOVEMENT
	EventBus.interaction_mode_changed.emit(current_mode)


func exit_movement_mode() -> void:
	current_mode = InteractionMode.DEFAULT
	EventBus.interaction_mode_changed.emit(current_mode)


func _on_turn_started() -> void:
	select_unit(null)
	selected_tile = null


func _on_unit_moved(unit: Unit, from_coord: Vector2i, to_coord: Vector2i) -> void:
	select_unit(null)
	selected_tile = null
	exit_movement_mode()
	EventBus.tile_deselected.emit()

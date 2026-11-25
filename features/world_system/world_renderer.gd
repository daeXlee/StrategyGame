class_name WorldRenderer
extends Node

# Tile Map Layers
@onready var terrain_layer: HexagonTileMapLayer = $TerrainLayer
@onready var selection_layer: HexagonTileMapLayer = $SelectionLayer
# Overlays
@onready var hover_overlay: HoverOverlay = $HoverOverlay


func render_world(map_coords: Array[Vector2i]) -> void:
	for map_coord in map_coords:
		terrain_layer.set_cell(map_coord, 0, Vector2i(0,0))
	terrain_layer.pathfinding_generate_points()


func render_hover(tile_coord: Vector2i) -> void:
	if terrain_layer.get_cell_source_id(tile_coord) == -1:
		clear_hover()
		return
	
	var cube_coords: Array[Vector3i] = [terrain_layer.map_to_cube(tile_coord)]
	var outlines = terrain_layer.cube_outlines(cube_coords)
	var points = outlines[0]
	points.append(points[0])
	hover_overlay.redraw(points)


func clear_hover() -> void:
	hover_overlay.redraw([])
	

func render_selection(map_coord: Vector2i) -> void:
	selection_layer.clear()
	selection_layer.set_cell(map_coord, 0, Vector2i(0,0))


func clear_selection() -> void:
	selection_layer.clear()

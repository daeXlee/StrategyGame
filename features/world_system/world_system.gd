class_name WorldSystem
extends Node2D

signal world_initialized

@onready var world_manager: WorldManager = $WorldManager
@onready var world_renderer: WorldRenderer = %WorldRenderer

  
func initialize_world(width: int, height: int) -> void:
	var tiles = world_manager.generate_world(width, height)
	world_renderer.render_world(tiles)
	world_initialized.emit()


func local_to_tile(local: Vector2) -> int:
	return world_manager.local_to_tile(local)


func tile_to_local(tile_id: int) -> Vector2:
	return world_manager.tile_to_local(tile_id)


func has_tile_at(local: Vector2) -> bool:
	var tile_coord := world_manager.game_map.local_to_map(local)
	return world_manager.has_tile(tile_coord)


func update_hover(local: Vector2) -> void:
	var tile_coord := world_manager.game_map.local_to_map(local)
	if world_manager.has_tile(tile_coord):
		world_manager.set_hover(tile_coord)
		world_renderer.render_hover(world_manager.hovered_tile)
	else:
		world_manager.remove_hover()
		world_renderer.clear_hover()


func clear_hover() -> void:
	world_manager.remove_hover()
	world_renderer.clear_hover()


func set_select(local: Vector2) -> void:
	var tile_coord := world_manager.game_map.local_to_map(local)
	world_manager.set_select(tile_coord)
	if world_manager.selected_tile:
		world_renderer.render_selection(tile_coord)
	else:
		world_renderer.clear_selection()


func clear_select() -> void:
	world_renderer.clear_selection()

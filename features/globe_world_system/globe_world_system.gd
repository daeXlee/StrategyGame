class_name GlobeWorldSystem
extends Node

# -1 means the click was off the globe
signal tile_hovered(tile_id: int)
signal tile_clicked(tile_id: int) 

# Game is the composition root: one topology, one graph, one character.
@export var world_frequency: int = 200
@export var world_seed: int = 12346

@onready var map: Map = $Map2D
@onready var hud: HUD = $HUD

var world: GlobeWorld
var navigation: GlobeNavigation

var north_pole: Vector3
var south_pole: Vector3
var north_pole_tile: int = -1
var south_pole_tile: int = -1

#region APIs
func initialize() -> void:
	var view_state: GlobeViewState = GlobeViewState.new()
	var topology: GlobeTopology = GlobeTopology.load_frequency(world_frequency)
	var terrain_generator: TerrainGenerator = TerrainGenerator.new(world_seed)
	if topology == null || terrain_generator == null:
		return

	navigation = GlobeNavigation.new(topology)
	world = GlobeWorld.new(topology, terrain_generator, navigation)

	map.initialize(view_state, world)
	map.hover_tile_updated.connect(_on_map_tile_hovered)
	map.tile_clicked.connect(_on_map_tile_selected)
	
	_identify_poles()
	hud.initialize(view_state, topology, terrain_generator, north_pole)


func get_tile(global_pos: Vector2) -> int:
	return map.global_to_tile(global_pos)


func tile_to_vector(tile_id: int) -> Vector3:
	return map.topology.get_tile_center(tile_id)


func update_selection(tile_id: int = -1) -> void:
	if tile_id == -1:
		map.clear_selected_tile()
	else:
		map.update_selected_tile(tile_id)


func add_entity(entity: Node2D) -> void:
	if entity is Unit:
		map.add_unit(entity)


func move_entity(entity: Node2D, tile_path: PackedInt64Array) -> void:
	map.move_entity(entity, tile_path)


func find_path(from_tile: int, to_tile: int) -> PackedInt64Array:
	if world == null:
		return PackedInt64Array()
	return world.find_tile_path(from_tile, to_tile)


func show_path(route: PackedInt64Array, reachable_steps: int) -> void:
	map.show_path(route, reachable_steps)


func clear_path() -> void:
	map.clear_path()

#endregion


func _on_map_tile_selected(tile_id: int) -> void:
	tile_clicked.emit(tile_id)
	## Path requests are owned by Game, never by Map2D or HUD.
	#var route: PackedInt64Array = navigation.find_path(
		#character.current_tile_id, destination_tile_id
	#)
	#if route.is_empty():
		#return
	## Finish the current tile edge before accepting a new route, so
	## movement always starts at the tile-center represented by its ID.
	#if character.edge_progress > 0.0:
		#return
	#character.follow_path(route)


func _process(delta: float) -> void:
	pass
	#if character != null:
		#character.advance(delta, map.topology)


func _identify_poles() -> void:
	var best_north_y: float = -INF

	# Find the pentagon closest to +Y.
	for tile_id in range(map.topology.get_tile_count()):
		if map.topology.faces[tile_id].size() != 5:
			continue

		var direction: Vector3 = map.topology.tile_centers[tile_id].normalized()

		if direction.y > best_north_y:
			best_north_y = direction.y
			north_pole_tile = tile_id
			north_pole = direction

	# Find the pentagon opposite our chosen north.
	var smallest_dot: float = INF

	for tile_id in range(map.topology.get_tile_count()):
		if map.topology.faces[tile_id].size() != 5:
			continue

		var direction: Vector3 = map.topology.tile_centers[tile_id].normalized()
		var alignment: float = north_pole.dot(direction)

		if alignment < smallest_dot:
			smallest_dot = alignment
			south_pole_tile = tile_id
			south_pole = direction


func _on_map_tile_hovered(tile_id: int) -> void:
	tile_hovered.emit(tile_id)

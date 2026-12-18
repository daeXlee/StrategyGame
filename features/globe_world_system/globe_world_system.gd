class_name GlobeWorldSystem
extends Node

# -1 means the click was off the globe
signal tile_hovered(tile_id: int)
signal tile_clicked(tile_id: int)
signal entity_movement_finished(entity: Node2D)

# Game is the composition root: one topology, one graph, one character.
@export var world_frequency: int = 200
@export var world_seed: int = 12346

@onready var map: Map2D = $Map2D
@onready var hud: HUD = $HUD

var world: GlobeWorld
var navigation: GlobeNavigation
# Single-entry route cache: the hover preview and the click that follows it
# ask for the same route. The graph is static today. If tiles ever become
# blocked or costs change, reset _cached_from to -1.
var _cached_route: PackedInt64Array = PackedInt64Array()
var _cached_from: int = -1
var _cached_to: int = -1

var north_pole: Vector3
var south_pole: Vector3
var north_pole_tile: int = -1
var south_pole_tile: int = -1

#region APIs
func initialize(saved_world: Dictionary = {}) -> bool:
	var is_loading: bool = not saved_world.is_empty()
	if is_loading:
		# The save decides the world's shape; the exports only apply to new games.
		world_frequency = int(saved_world.get("topology_frequency", world_frequency))
		world_seed = int(saved_world.get("world_seed", world_seed))
	
	var view_state: GlobeViewState = GlobeViewState.new()
	var topology: GlobeTopology = GlobeTopology.load_frequency(world_frequency)
	var terrain_generator: TerrainGenerator = TerrainGenerator.new(world_seed)
	if topology == null || terrain_generator == null:
		return false

	navigation = GlobeNavigation.new(topology)
	world = GlobeWorld.new(topology, terrain_generator, navigation)

	# Apply saved data BEFORE the renderers exist, so their first meshes
	# already use the loaded colors.
	if is_loading and not world.load_from_dict(saved_world):
		return false

	map.initialize(view_state, world)
	map.hover_tile_updated.connect(_on_map_tile_hovered)
	map.tile_clicked.connect(_on_map_tile_selected)
	map.entity_movement_finished.connect(_on_map_entity_movement_finished)
	
	_identify_poles()
	hud.initialize(view_state, topology, world, north_pole)
	return true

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
	if from_tile != _cached_from or to_tile != _cached_to:
		_cached_route = world.find_tile_path(from_tile, to_tile)
		_cached_from = from_tile
		_cached_to = to_tile
	# Callers get their own copy so they can't change the cache.
	return _cached_route.duplicate()


func show_path(route: PackedInt64Array, reachable_steps: int) -> void:
	map.show_path(route, reachable_steps)


func clear_path() -> void:
	map.clear_path()

#endregion


func _on_map_tile_selected(tile_id: int) -> void:
	tile_clicked.emit(tile_id)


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


func _on_map_entity_movement_finished(entity: Node2D) -> void:
	entity_movement_finished.emit(entity)

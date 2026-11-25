extends Node

# Game is the composition root: one topology, one graph, one character.
@export var world_frequency: int = 200
@export var world_seed: int = 12346

@onready var map: Map = $Map2D
@onready var hud: HUD = $HUD

var character: WorldCharacter
var navigation: GlobeNavigation

var north_pole: Vector3
var south_pole: Vector3
var north_pole_tile: int = -1
var south_pole_tile: int = -1

#region APIs
func initialize() -> void:
	var topology: GlobeTopology = GlobeTopology.load_frequency(world_frequency)
	var terrain_generator: TerrainGenerator = TerrainGenerator.new(world_seed)
	var world: GlobeWorld = GlobeWorld.new(topology, terrain_generator, navigation)
	var view_state: GlobeViewState = GlobeViewState.new()
	
	navigation = GlobeNavigation.new(topology)
	map.initialize(view_state, topology, terrain_generator)
	map.tile_selected.connect(_on_tile_selected)
	
	_identify_poles()
	hud.initialize(view_state, topology, terrain_generator, north_pole)
	
	var tile_id = world.find_nearest_tile(view_state.center)

	print("Tile: ", tile_id)
	print("Neighbors: ", world.get_tile_neighbors(tile_id).size())
	print("Elevation: ", world.get_elevation(
		world.get_tile_center(tile_id)
	))
	
	# TEMP Create Init Char
	character = WorldCharacter.new()
	var starting_tile: int = Map2DProjection.nearest_tile(topology, view_state.center)
	character.place_at(starting_tile, topology)
	map.add_character(character)


func get_tile(global_pos: Vector2) -> int:
	return map.global_to_tile(global_pos)

#endregion


func _on_tile_selected(destination_tile_id: int) -> void:
	# Path requests are owned by Game, never by Map2D or HUD.
	var route: PackedInt64Array = navigation.find_path(
		character.current_tile_id, destination_tile_id
	)
	if route.is_empty():
		return
	# Finish the current tile edge before accepting a new route, so
	# movement always starts at the tile-center represented by its ID.
	if character.edge_progress > 0.0:
		return
	character.follow_path(route)


func _process(delta: float) -> void:
	if character != null:
		character.advance(delta, map.topology)
		
		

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

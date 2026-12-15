class_name Map2DEntities
extends Node2D

# Visual-only component. No pathfinding or simulation here.
# Each entity's position is stored as a point on the sphere and projected to
# screen space whenever the view changes.

var topology: GlobeTopology
var view_state: GlobeViewState
var entities: Dictionary = {}  # Test: Key: node.name, Value: Vector3 (spherical position)
var tile_spacing: float = 0.0


func setup(
	shared_topology: GlobeTopology,
	shared_view_state: GlobeViewState,
	#shared_character: WorldCharacter,
	spacing: float
) -> void:
	topology = shared_topology
	view_state = shared_view_state
	tile_spacing = spacing
	assert(view_state != null, "EntityOverlay requires a GlobeViewState.")
	assert(topology != null && topology.get_tile_count() > 0, "EntityOverlay requires a valid GlobeTopology")
	refresh()


func refresh() -> void:
	if topology == null or view_state == null:
		return
	
	for child in get_children():
		_refresh_entity(child as Node2D)
	
	for entity in get_children():
		var spherical_pos: Vector3 = entities[entity.name]
		entity.visible = Map2DProjection.visible(spherical_pos, view_state)
		if entity.visible:
			entity.position = Map2DProjection.project(spherical_pos, view_state)

	queue_redraw()


# TODO: Define a custom Entity class that exposes dimension properties
func add_entity(entity: Node2D, spherical_pos: Vector3, dimensions: Vector2) -> void:
	var source_width: float = maxf(dimensions.x, dimensions.y)
	if source_width > 0.0:
		entity.scale = Vector2.ONE * (tile_spacing * 0.75 / source_width)
	else:
		push_warning("Map2DEntities.add_entity: zero-size entity, scale left unchanged")
	add_child(entity)
	entities[entity.name] = spherical_pos
	_refresh_entity(entity)


func set_entity_position(entity: Node2D, spherical_pos: Vector3) -> void:
	if not entities.has(entity.name):
		push_error("Map2DEntities.set_entity_position: unknown entity %s" % entity.name)
		return
	entities[entity.name] = spherical_pos
	_refresh_entity(entity)


func _refresh_entity(entity: Node2D) -> void:
	if entity == null or not entities.has(entity.name):
		return
	var spherical_pos: Vector3 = entities[entity.name]
	entity.visible = Map2DProjection.visible(spherical_pos, view_state)
	if entity.visible:
		entity.position = Map2DProjection.project(spherical_pos, view_state)

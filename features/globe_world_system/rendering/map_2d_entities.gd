class_name Map2DEntities
extends Node2D

# Visual-only component. No pathfinding or simulation here.
# Each entity's position is stored as a point on the sphere and projected to
# screen space whenever the view changes.

signal movement_finished(entity: Node2D)

@export_range(1.0, 30.0, 0.5) var tiles_per_second: float = 5.0

var topology: GlobeTopology
var view_state: GlobeViewState
var entities: Dictionary = {}  # Test: Key: node.name, Value: Vector3 (spherical position)
var tile_spacing: float = 0.0
var active_moves: Dictionary = {}  # Entities currently animating. Key: node.name, Value: EntityMove.

# One entity travelling along a list of sphere positions.
class EntityMove extends RefCounted:
	var entity: Node2D
	var points: PackedVector3Array
	var segment: int = 0       # currently travelling points[segment] -> points[segment + 1]
	var progress: float = 0.0  # 0..1 along that segment


func _ready() -> void:
	set_process(false)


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


# Animates an entity through a list of sphere positions (the tile centers of
# its path, start tile first). movement_finished is ALWAYS emitted, even when
# the move is invalid, so callers that lock input never wait forever.
func move_entity_along(entity: Node2D, points: PackedVector3Array) -> void:
	if not entities.has(entity.name):
		push_error("Map2DEntities: unknown entity %s" % entity.name)
		movement_finished.emit(entity)
		return

	# A new order replaces a move still in progress.
	if active_moves.has(entity.name):
		_finish_move(entity.name)

	if points.size() < 2:
		movement_finished.emit(entity)
		return

	var entity_move := EntityMove.new()
	entity_move.entity = entity
	entity_move.points = points
	active_moves[entity.name] = entity_move

	# Start exactly on the first tile.
	entities[entity.name] = points[0]
	_refresh_entity(entity)
	set_process(true)


func _process(delta: float) -> void:
	var finished: Array[StringName] = []

	for key: StringName in active_moves.keys():
		var entity_move: EntityMove = active_moves[key]
		if not is_instance_valid(entity_move.entity):
			active_moves.erase(key)
			continue

		var last_point: int = entity_move.points.size() - 1
		entity_move.progress += delta * tiles_per_second

		# Carry leftover time into following segments so speed stays constant.
		while entity_move.progress >= 1.0 and entity_move.segment < last_point:
			entity_move.progress -= 1.0
			entity_move.segment += 1

		if entity_move.segment >= last_point:
			finished.append(key)
			continue

		entities[key] = _interpolate_on_sphere(
			entity_move.points[entity_move.segment],
			entity_move.points[entity_move.segment + 1],
			entity_move.progress
		)
		_refresh_entity(entity_move.entity)

	# Finish after the loop: signal handlers may start new moves.
	for key in finished:
		_finish_move(key)

	if active_moves.is_empty():
		set_process(false)


func _finish_move(key: StringName) -> void:
	var entity_move: EntityMove = active_moves[key]
	active_moves.erase(key)
	if is_instance_valid(entity_move.entity):
		entities[key] = entity_move.points[entity_move.points.size() - 1]
		_refresh_entity(entity_move.entity)
		movement_finished.emit(entity_move.entity)
	if active_moves.is_empty():
		set_process(false)


# Great-circle interpolation. Direction is slerped and the length is lerped,
# so it stays correct if tile centers sit at slightly different radii.
func _interpolate_on_sphere(from_pos: Vector3, to_pos: Vector3, weight: float) -> Vector3:
	var from_dir: Vector3 = from_pos.normalized()
	var to_dir: Vector3 = to_pos.normalized()
	if from_dir.is_equal_approx(to_dir):
		return to_pos
	var length: float = lerpf(from_pos.length(), to_pos.length(), weight)
	return from_dir.slerp(to_dir, weight) * length


func _refresh_entity(entity: Node2D) -> void:
	if entity == null or not entities.has(entity.name):
		return
	var spherical_pos: Vector3 = entities[entity.name]
	entity.visible = Map2DProjection.visible(spherical_pos, view_state)
	if entity.visible:
		entity.position = Map2DProjection.project(spherical_pos, view_state)

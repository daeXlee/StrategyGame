class_name Map2D
extends Node2D

# Requires: Map2D (Node2D) -> Camera2D, TerrainRenderer (MeshInstance2D)
# TerrainRenderer acts as a container for persistent chunk MeshInstance2D nodes.
@onready var camera: Camera2D = $Camera
@onready var terrain: TerrainRenderer = $TerrainRenderer
@onready var entity_overlay: Map2DEntities = $EntityOverlay
@onready var path_overlay: PathOverlay = $PathOverlay

@export_range(32, 1024, 32) var tiles_per_chunk: int = 256
@export_range(8, 512, 8) var max_cached_chunks: int = 128
@export_range(8, 60, 1) var tiles_across_at_max_zoom_out: int = 260
@export_range(1.0, 32.0, 1.0) var zoom_in_multiplier: float = 16.0
@export_range(1.0, 10.0, 0.5) var overscan_tiles: float = 4.0
# 1.0 means approximately one projected pixel of movement per mouse pixel
# near the center of the orthographic projection.
@export_range(0.1, 3.0, 0.1) var drag_response: float = 1.0
# Shared Project Shader for meshes
@export var projection_material: ShaderMaterial

const DRAG_THRESHOLD_PIXELS: float = 6.0
const ZOOM_STEP: float = 1.15
const SYNC_INTERVAL: float = 0.5

signal tile_clicked(tile_id: int)
signal hover_tile_updated(tile_id: int)
signal entity_movement_finished(entity: Node2D)

var view_state: GlobeViewState  # Single source of geographic orientation (including slider roll).
var terrain_generator: TerrainGenerator
var topology: GlobeTopology
var world: GlobeWorld
var tile_spacing: float = 0.0
var tile_angle: float = 0.0
var minimum_zoom: float = 1.0
var move_speed: float = 0.0
var is_left_pressed: bool = false
var press_position: Vector2 = Vector2.ZERO
var is_dragging: bool = false
var view_dirty: bool = false
var sync_elapsed: float = 0.0
var last_synced_center: Vector3 = Vector3(1, 0, 0)
var hovered_tile: int = -1

# Projection axes are derived from Game's shared GlobeViewState.
var center: Vector3:
	get:
		return view_state.center

var east: Vector3:
	get:
		return view_state.east

var north: Vector3:
	get:
		return view_state.north

func initialize(state: GlobeViewState, globe_world: GlobeWorld) -> void:
	assert(state != null, "Map requires a GlobeViewState.")
	assert(globe_world != null, "Mapp requires a GlobeWorld.")
	assert(globe_world.topology != null && globe_world.topology.get_tile_count() > 0, "Map requires a valid GlobeTopology")
	assert(globe_world.terrain_generator != null, "Map requires a TerrainGenerator")
	assert(projection_material != null, "Map requires Shader Material")
	
	view_state = state
	world = globe_world
	topology = world.topology
	terrain_generator = world.terrain_generator

	# An approximate spacing between centers of regular hexagonal tiles.
	# Tile area ~ 4*pi*R^2/N; hex area ~ sqrt(3)/2 * spacing^2.
	tile_angle = sqrt(8.0 * PI / (sqrt(3.0) * float(topology.get_tile_count())))
	tile_spacing = topology.radius * tile_angle
	move_speed = tile_angle * 5.0
	
	# Retain the original node, but make it a container for chunk meshes.
	terrain.position = Vector2.ZERO
	camera.position = Vector2.ZERO
	camera.make_current()
	
	var viewport_width: float = get_viewport_rect().size.x
	minimum_zoom = viewport_width / (
		float(tiles_across_at_max_zoom_out) * tile_spacing
	)
	camera.zoom = Vector2.ONE * minimum_zoom
	
	_update_projection()
	
	terrain.initialize(terrain_generator, topology, projection_material, tiles_per_chunk, max_cached_chunks)
	entity_overlay.setup(topology, view_state, tile_spacing)
	path_overlay.setup(topology, view_state, tile_spacing)
	_reconcile_view()
	
	view_state.orientation_changed.connect(_on_orientation_changed)
	# A lost button-release event must never leave the map in drag mode.
	get_viewport().mouse_exited.connect(_cancel_press)
	get_window().focus_exited.connect(_cancel_press)
	
	print("Chunk index ready: ", terrain.get_chunk_count(), " chunks")


func add_unit(unit: Unit) -> void:
	var spherical_pos: Vector3 = topology.get_tile_center(unit.tile_id)
	entity_overlay.add_entity(unit, spherical_pos, unit.get_size())
	if Map2DProjection.visible(spherical_pos, view_state):
		entity_overlay.refresh()


# tile_path[0] is the start tile; the last element is the destination.
# The sprite animates along the path; entity_movement_finished fires on arrival.
func move_entity(entity: Node2D, tile_path: PackedInt64Array) -> void:
	var points := PackedVector3Array()
	for tile_id in tile_path:
		points.append(topology.get_tile_center(int(tile_id)))
	entity_overlay.move_entity_along(entity, points)


func global_to_tile(global_pos: Vector2) -> int:
	var spherical_position: Vector3 = Map2DProjection.unproject(
		to_local(global_pos), view_state, topology.radius
	)
	if spherical_position == Vector3.ZERO:
		return -1  # outside the projected disk
	return world.find_nearest_tile(spherical_position)


func update_hovered_tile() -> void:
	var tile_id: int = global_to_tile(get_global_mouse_position())
	if tile_id == hovered_tile:
		return
	hovered_tile = tile_id
	if tile_id < 0:
		terrain.clear_hover()
	else:
		terrain.update_hover(tile_id)
	# Gameplay hover is paused while dragging so that path previews don't run
	# A* for every tile the cursor crosses. See _cancel_press().
	if not is_dragging:
		hover_tile_updated.emit(tile_id)


func update_selected_tile(tile_id: int) -> void:
	terrain.update_selection(tile_id)


func clear_selected_tile() -> void:
	terrain.clear_selection()


func show_path(route: PackedInt64Array, reachable_steps: int) -> void:
	path_overlay.show_path(route, reachable_steps)


func clear_path() -> void:
	path_overlay.clear_path()


func _process(delta: float) -> void:
	_handle_movement(delta)

# Should only handle map / terrain specific inputs
func _unhandled_input(event: InputEvent) -> void:
	if topology == null:
		return

	if event.is_action_pressed("zoom_in"):
		_change_zoom(ZOOM_STEP)
	elif event.is_action_pressed("zoom_out"):
		_change_zoom(1.0 / ZOOM_STEP)
	elif event.is_action_pressed("left_click") and event is InputEventMouse:
		is_left_pressed = true
		press_position = (event as InputEventMouse).position
	elif event.is_action_released("left_click"):
		_finish_left_press()
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)


func _handle_mouse_motion(motion: InputEventMouseMotion) -> void:
	if is_left_pressed:
		# A release outside the window may never reach this handler.
		if not Input.is_action_pressed("left_click") \
		or not get_viewport().get_visible_rect().has_point(motion.position):
			_cancel_press()
		elif is_dragging:
			_drag_globe(motion.relative)
		elif motion.position.distance_to(press_position) >= DRAG_THRESHOLD_PIXELS:
			# The press just became a drag. Apply the movement since the
			# press so no pixels are lost to the threshold.
			is_dragging = true
			hover_tile_updated.emit(-1)  # Clears path previews while panning.
			_drag_globe(motion.position - press_position)

	# While dragging, the rotation already refreshes the hovered tile.
	if not is_dragging:
		update_hovered_tile()


func _finish_left_press() -> void:
	if not is_left_pressed:
		return
	var was_dragging: bool = is_dragging
	_cancel_press()
	if not was_dragging:
		tile_clicked.emit(global_to_tile(get_global_mouse_position()))


# Ends a press without emitting a lcick (also used for lost-release recovery)
func _cancel_press() -> void:
	var was_dragging: bool = is_dragging
	is_left_pressed = false
	is_dragging = false
	if not was_dragging or topology == null:
		return
	if view_dirty:
		_reconcile_view()
	# Gameplay hover resumes now that the drag is over.
	hover_tile_updated.emit(hovered_tile)


func _drag_globe(relative: Vector2) -> void:
	if relative.length_squared() <= 0.0:
		return
	var direction: Vector3 = (-east * relative.x + north * relative.y).normalized()
	var angle: float = (
		relative.length() * drag_response / (camera.zoom.x * topology.radius)
	)
	_move_globe(direction, angle)


func _handle_movement(delta: float) -> void:
	if topology == null: return
	
	var movement: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_down", "ui_up")
	if movement.length_squared() > 0.0:
		var direction: Vector3 = (east * movement.x + north * movement.y).normalized()
		_move_globe(direction, move_speed * delta)
	
	if not view_dirty: return
	
	sync_elapsed += delta
	# Our visible chunk selection includes an overscan buffer. Keep it
	# current once the projection has moved through roughly half of it.
	# The timer also guarantees reconciliation after smaller movements.
	var movement_limit: float = tile_angle * maxf(1.0, overscan_tiles * 0.5)
	if center.angle_to(last_synced_center) >= movement_limit \
	or sync_elapsed >= SYNC_INTERVAL:
		_reconcile_view()


func _move_globe(direction: Vector3, angle: float) -> void:
	# Rotate the globe toward the movement direction.
	var rotation_axis: Vector3 = center.cross(direction)

	# GlobeViewState handles the actual rotation.
	view_state.rotate(rotation_axis, angle)

	# Preserve your existing chunk synchronization.
	view_dirty = true


func _reconcile_view() -> void:
	if topology == null:
		return
	terrain.update_visible_chunks(center, get_viewport_rect().size, camera.zoom, tile_spacing, overscan_tiles)

	last_synced_center = center
	view_dirty = false
	sync_elapsed = 0.0


func _change_zoom(factor: float) -> void:
	var new_zoom: float = clampf(
		camera.zoom.x * factor,
		minimum_zoom,
		minimum_zoom * zoom_in_multiplier
	)
	if is_equal_approx(new_zoom, camera.zoom.x): return
	camera.zoom = Vector2.ONE * new_zoom
	view_dirty = true
	# Zoom can instantly expose a different set of chunks.
	_reconcile_view()


func _on_orientation_changed() -> void:
	_update_projection()
	view_dirty = true
	entity_overlay.refresh()
	path_overlay.refresh()
	update_hovered_tile()


func _on_entity_movement_finished(entity: Node2D) -> void:
	entity_movement_finished.emit(entity)


func _update_projection() -> void:
	# These parameters are shared by ALL chunk mesh instances.
	projection_material.set_shader_parameter("globe_center", center)
	projection_material.set_shader_parameter("globe_east", east)
	projection_material.set_shader_parameter("globe_north", north)

class_name Map
extends Node2D

# Requires: Map2D (Node2D) -> Camera2D, TerrainRenderer (MeshInstance2D)
# TerrainRenderer acts as a container for persistent chunk MeshInstance2D nodes.
@onready var camera: Camera2D = $Camera2D
@onready var terrain: MeshInstance2D = $TerrainRenderer
@onready var entity_overlay: Map2DEntities = $EntityOverlay

@export_range(32, 1024, 32) var tiles_per_chunk: int = 256
@export_range(8, 512, 8) var max_cached_chunks: int = 128
@export_range(8, 60, 1) var tiles_across_at_max_zoom_out: int = 260
@export_range(1.0, 32.0, 1.0) var zoom_in_multiplier: float = 16.0
@export_range(1.0, 10.0, 0.5) var overscan_tiles: float = 4.0

const PROJECTION_SHADER = preload("res://features/globe_world_system/rendering/orthographic_2d.gdshader")

signal tile_selected(tile_id: int)
signal tile_hovered(tile_id: int)

var terrain_generator: TerrainGenerator
var topology: GlobeTopology
var character: WorldCharacter
var projection_material: ShaderMaterial
var outline_material: ShaderMaterial
var world: GlobeWorld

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

# Single source of geographic orientation (including slider roll).
var view_state: GlobeViewState

# 1.0 means approximately one projected pixel of movement per mouse pixel
# near the center of the orthographic projection.
@export_range(0.1, 3.0, 0.1) var drag_response: float = 1.0

var tile_spacing: float = 0.0
var tile_angle: float = 0.0
var minimum_zoom: float = 1.0
var move_speed: float = 0.0
var is_dragging: bool = false

# Chunk meshes and geographic partitions are managed in a helper class.
var chunks: Map2DChunks

var view_dirty: bool = false
var sync_elapsed: float = 0.0
const SYNC_INTERVAL: float = 0.5
var last_synced_center: Vector3 = Vector3(1, 0, 0)
var hovered_tile: int = -1


func initialize(state: GlobeViewState, topo: GlobeTopology, generator: TerrainGenerator) -> void:
	view_state = state
	topology = topo
	terrain_generator = generator
	
	assert(view_state != null, "Map requires a GlobeViewState.")
	assert(topology != null || topology.get_tile_count() > 0, "Map requires a valid GlobeTopology")
	assert(terrain_generator != null, "Map requires a TerrainGenerator")
	
	# An approximate spacing between centers of regular hexagonal tiles.
	# Tile area ~ 4*pi*R^2/N; hex area ~ sqrt(3)/2 * spacing^2.
	tile_angle = sqrt(8.0 * PI / (sqrt(3.0) * float(topology.get_tile_count())))
	tile_spacing = topology.radius * tile_angle
	move_speed = tile_angle * 5.0

	projection_material = ShaderMaterial.new()
	projection_material.shader = PROJECTION_SHADER

	# Retain the original node, but make it a container for chunk meshes.
	terrain.mesh = null
	terrain.position = Vector2.ZERO
	camera.position = Vector2.ZERO
	camera.make_current()

	# A lost button-release event must never leave the map in drag mode.
	get_viewport().mouse_exited.connect(stop_dragging)
	get_window().focus_exited.connect(stop_dragging)

	var viewport_width: float = get_viewport_rect().size.x
	minimum_zoom = viewport_width / (
		float(tiles_across_at_max_zoom_out) * tile_spacing
	)
	camera.zoom = Vector2.ONE * minimum_zoom
	update_projection()
	chunks = Map2DChunks.new()
	chunks.setup(
		topology, terrain, projection_material, terrain_generator,
		tiles_per_chunk, max_cached_chunks
	)
	reconcile_view()
	
	view_state.orientation_changed.connect(on_orientation_changed)

	print("Chunk index ready: ", chunks.get_chunk_count(), " chunks")


func add_character(char: WorldCharacter) -> void:
	character = char
	if character != null:
		entity_overlay.setup(topology, view_state, character, tile_spacing)


func global_to_tile(global_pos: Vector2) -> int:
	var local_position: Vector2 = to_local(global_pos)
	var spherical_position: Vector3 = Map2DProjection.unproject(local_position, view_state, topology.radius)
	if spherical_position == Vector3.ZERO:
		return -1
	if world != null:
		return world.find_nearest_tile(spherical_position)
	return Map2DProjection.nearest_tile(topology, spherical_position)


func render_hover(tile_id: int) -> void:
	if tile_id == -1:
		print("Invalid tile")
		return
	
	if tile_id != hovered_tile:
		hovered_tile = tile_id
		chunks.update_hover(tile_id)
		tile_hovered.emit(tile_id)


func _process(delta: float) -> void:
	if topology == null:
		return

	var movement: Vector2 = Input.get_vector(
		"ui_left", "ui_right", "ui_down", "ui_up"
	)
	if movement.length_squared() > 0.0:
		var direction: Vector3 = (
			east * movement.x + north * movement.y
		).normalized()
		move_globe(direction, move_speed * delta)

	if not view_dirty:
		return

	sync_elapsed += delta

	# Our visible chunk selection includes an overscan buffer. Keep it
	# current once the projection has moved through roughly half of it.
	# The timer also guarantees reconciliation after smaller movements.
	var movement_limit: float = tile_angle * maxf(1.0, overscan_tiles * 0.5)
	if center.angle_to(last_synced_center) >= movement_limit \
	or sync_elapsed >= SYNC_INTERVAL:
		reconcile_view()


func _unhandled_input(event: InputEvent) -> void:
	if topology == null:
		return

	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				is_dragging = true
			else:
				stop_dragging()
		elif button.pressed and button.button_index == MOUSE_BUTTON_RIGHT:
			var tile_id: int = screen_to_tile()
			if tile_id >= 0:
				tile_selected.emit(tile_id)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			change_zoom(1.15)
		elif button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			change_zoom(1.0 / 1.15)
	
	if event is InputEventMouseMotion:
		var tile_id: int = screen_to_tile()
		if tile_id >= 0:
			render_hover(tile_id)
			tile_hovered.emit(tile_id)
	
	if event is InputEventMouseMotion and is_dragging:
		var motion: InputEventMouseMotion = event

		# A release outside the game window may never reach this handler.
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			stop_dragging()
			return

		if not get_viewport().get_visible_rect().has_point(motion.position):
			stop_dragging()
			return

		# Convert screen-pixel displacement directly into an angular
		# change; do not compare almost identical sphere positions.
		var delta_pixels: Vector2 = motion.relative
		var pixel_distance: float = delta_pixels.length()
		if pixel_distance > 0.0:
			var direction: Vector3 = (
				-east * delta_pixels.x + north * delta_pixels.y
			).normalized()
			var angle: float = (
				pixel_distance * drag_response
				/ (camera.zoom.x * topology.radius)
			)
			move_globe(direction, angle)


func change_zoom(factor: float) -> void:
	var new_zoom: float = clampf(
		camera.zoom.x * factor,
		minimum_zoom,
		minimum_zoom * zoom_in_multiplier
	)
	if is_equal_approx(new_zoom, camera.zoom.x):
		return
	camera.zoom = Vector2.ONE * new_zoom
	view_dirty = true
	# Zoom can instantly expose a different set of chunks.
	reconcile_view()


func move_globe(
	direction: Vector3,
	angle: float
) -> void:
	# Rotate the globe toward the movement direction.
	var rotation_axis: Vector3 = center.cross(direction)

	# GlobeViewState handles the actual rotation.
	view_state.rotate(rotation_axis, angle)

	# Preserve your existing chunk synchronization.
	view_dirty = true



func stop_dragging() -> void:
	if not is_dragging:
		return
	is_dragging = false
	# One final, event-driven check; no extra per-frame work.
	if topology != null and view_dirty:
		reconcile_view()


func reconcile_view() -> void:
	if topology == null:
		return
	chunks.update_visible_chunks(
		center, get_viewport_rect().size,
		camera.zoom, tile_spacing, overscan_tiles
	)
	last_synced_center = center
	view_dirty = false
	sync_elapsed = 0.0



func on_orientation_changed() -> void:
	update_projection()
	view_dirty = true
	if character != null:
		entity_overlay.refresh()


func update_projection() -> void:
	# These parameters are shared by ALL chunk mesh instances.
	projection_material.set_shader_parameter("globe_center", center)
	projection_material.set_shader_parameter("globe_east", east)
	projection_material.set_shader_parameter("globe_north", north)


# The mouse is in the same CanvasItem/world space used by the projection.
# Unproject to the front hemisphere, then resolve a tile ID.
func screen_to_tile() -> int:
	var mouse_map_position: Vector2 = to_local(get_global_mouse_position())
	var spherical_position: Vector3 = Map2DProjection.unproject(
		mouse_map_position, view_state, topology.radius
	)
	if spherical_position == Vector3.ZERO:
		return -1
	if world != null:
		return world.find_nearest_tile(spherical_position)
	return Map2DProjection.nearest_tile(topology, spherical_position)

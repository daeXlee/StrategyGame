class_name PathOverlay
extends Node2D

# Visual-only. Draws a finished tile route on the projected globe.
# It never computes paths; it is handed a route and how much of it is reachable.

const LINE_WIDTH_IN_TILES: float = 0.15
const MARKER_RADIUS_IN_TILES: float = 0.22
const LINE_WIDTH_PX: float = 2.0
const REACHABLE_COLOR: Color = Color(1.0, 0.85, 0.4, 0.9)
const UNREACHABLE_COLOR: Color = Color(1.0, 0.85, 0.4, 0.3)

var topology: GlobeTopology
var view_state: GlobeViewState
var tile_spacing: float = 0.0
var route: PackedInt64Array = PackedInt64Array()
var reachable_steps: int = 0


func setup(
	shared_topology: GlobeTopology,
	shared_view_state: GlobeViewState,
	spacing: float
) -> void:
	assert(shared_topology != null, "PathOverlay requires a GlobeTopology.")
	assert(shared_view_state != null, "PathOverlay requires a GlobeViewState.")
	topology = shared_topology
	view_state = shared_view_state
	tile_spacing = spacing


# route[0] is the start tile. reachable_steps is how many steps of the route
# are drawn solid; the rest is drawn faded.
func show_path(tile_route: PackedInt64Array, steps: int) -> void:
	route = tile_route
	reachable_steps = clampi(steps, 0, maxi(route.size() - 1, 0))
	queue_redraw()


func clear_path() -> void:
	if route.is_empty():
		return
	route = PackedInt64Array()
	reachable_steps = 0
	queue_redraw()


# Call when the globe orientation changes.
func refresh() -> void:
	if not route.is_empty():
		queue_redraw()


func _draw() -> void:
	if route.size() < 2 or topology == null or view_state == null:
		return

	#var width: float = tile_spacing * LINE_WIDTH_IN_TILES
	var canvas_scale: float = get_global_transform_with_canvas().x.length()
	var width: float = LINE_WIDTH_PX / maxf(canvas_scale, 0.0001)

	# Segment i joins route[i] and route[i + 1], which is step i + 1.
	for i in range(route.size() - 1):
		var from_pos: Vector3 = topology.get_tile_center(int(route[i]))
		var to_pos: Vector3 = topology.get_tile_center(int(route[i + 1]))
		# Segments touching the far side of the globe are skipped.
		if not Map2DProjection.visible(from_pos, view_state) \
		or not Map2DProjection.visible(to_pos, view_state):
			continue
		var color: Color = REACHABLE_COLOR if i < reachable_steps else UNREACHABLE_COLOR
		draw_line(
			Map2DProjection.project(from_pos, view_state),
			Map2DProjection.project(to_pos, view_state),
			color, width, false
		)

	if reachable_steps > 0:
		_draw_marker(int(route[reachable_steps]), REACHABLE_COLOR)
	if reachable_steps < route.size() - 1:
		_draw_marker(int(route[route.size() - 1]), UNREACHABLE_COLOR)


func _draw_marker(tile_id: int, color: Color) -> void:
	var center: Vector3 = topology.get_tile_center(tile_id)
	if not Map2DProjection.visible(center, view_state):
		return
	draw_circle(
		Map2DProjection.project(center, view_state),
		tile_spacing * MARKER_RADIUS_IN_TILES,
		color
	)

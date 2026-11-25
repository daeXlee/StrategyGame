class_name Map2DProjection
extends RefCounted

# One CPU convention matching orthographic_2d.gdshader.
# Coordinates are in Map2D's local space, BEFORE Camera2D zoom.

static func project(world_position: Vector3, view: GlobeViewState) -> Vector2:
	return Vector2(
		world_position.dot(view.east),
		-world_position.dot(view.north)
	)


static func visible(world_position: Vector3, view: GlobeViewState) -> bool:
	return world_position.dot(view.center) >= 0.0


# Return a point on the FRONT hemisphere. The zero vector signals
# that the click is outside the globe's projected circular disk.
static func unproject(map_position: Vector2, view: GlobeViewState, radius: float) -> Vector3:
	var x: float = map_position.x
	var y: float = -map_position.y
	var r_squared: float = radius * radius
	var planar_squared: float = x * x + y * y
	if planar_squared > r_squared:
		return Vector3.ZERO
	var depth: float = sqrt(maxf(0.0, r_squared - planar_squared))
	return (view.east * x + view.north * y + view.center * depth).normalized() * radius


# Initial version: exact nearest-center search. This is called only on
# a destination click (not every frame), and works at any frequency.
static func nearest_tile(topology: GlobeTopology, world_position: Vector3) -> int:
	if topology == null or topology.get_tile_count() == 0:
		return -1
	var direction: Vector3 = world_position.normalized()
	if direction.length_squared() < 0.5:
		return -1
	var best_id: int = -1
	var best_dot: float = -2.0
	for tile_id in range(topology.get_tile_count()):
		var score: float = direction.dot(topology.tile_centers[tile_id])
		if score > best_dot:
			best_dot = score
			best_id = tile_id
	return best_id

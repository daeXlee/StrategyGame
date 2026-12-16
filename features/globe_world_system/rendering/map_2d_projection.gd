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

class_name GeologySimulation
extends RefCounted

# GlobeWorld owns change notifications. Simulations only modify world data.

# Operates on the authoritative tile elevation array in GlobeWorld.
# Geological algorithms live here, not in TerrainGenerator or renderers.
# No simulation runs automatically; Game chooses when to advance geology.

var world: GlobeWorld

# Initial plate/crust assignment. Distinct from tectonic movement, which is
# intentionally not implemented yet. Call once after GlobeWorld is created.
var plate_centers: PackedVector3Array = PackedVector3Array()

func _init(shared_world: GlobeWorld) -> void:
	world = shared_world
	# Register the active geology domain with GlobeWorld for read-only map queries.
	if world != null:
		world.register_geology(self)


func is_ready() -> bool:
	return world != null and world.topology != null and world.tile_data != null \
		and world.tile_data.elevation.size() == world.topology.get_tile_count()


# Example process 1: a smoothly tapering uplift/subsidence centered on a
# geographic direction. radius_degrees is the spherical angular radius.
# Returns the number of modified tiles. Negative height_change_m = subsidence.
func apply_radial_uplift(
	center: Vector3,
	radius_degrees: float,
	height_change_m: float
) -> int:
	if not is_ready() or center.length_squared() <= 0.0 or radius_degrees <= 0.0:
		return 0

	var center_direction: Vector3 = center.normalized()
	var radius_radians: float = deg_to_rad(minf(radius_degrees, 180.0))
	var heights: PackedFloat32Array = world.tile_data.elevation
	var modified := PackedInt32Array()

	for tile_id in range(heights.size()):
		var direction: Vector3 = world.topology.tile_centers[tile_id].normalized()
		var angle: float = acos(clampf(center_direction.dot(direction), -1.0, 1.0))
		if angle >= radius_radians:
			continue
		var t: float = angle / radius_radians
		# Smoothly approaches zero at the boundary (cubic smoothstep falloff).
		var smoothstep: float = t * t * (3.0 - 2.0 * t)
		var change: float = height_change_m * (1.0 - smoothstep)
		var previous: float = heights[tile_id]
		heights[tile_id] = previous + change
		if heights[tile_id] != previous:
			modified.append(tile_id)

	world.tile_data.elevation = heights
	if not modified.is_empty():
		world.terrain.notify_elevation_changed(modified)
	return modified.size()


# Example process 2: simple neighbor-based height relaxation. This is a
# numerical smoothing experiment, NOT a physically faithful erosion model:
# it does not yet account for sediment conservation, flow, or tile areas.
# Uses a separate output buffer so all tiles read the same previous state.
# strength in [0, 1]; iterations >= 1. Returns number of passes completed.
func relax_slopes(strength: float = 0.1, iterations: int = 1) -> int:
	if not is_ready() or iterations <= 0:
		return 0

	var weight: float = clampf(strength, 0.0, 1.0)
	if weight <= 0.0:
		return 0

	var heights: PackedFloat32Array = world.tile_data.elevation
	var original_heights: PackedFloat32Array = heights.duplicate()
	var next_heights := PackedFloat32Array()
	next_heights.resize(heights.size())

	for _iteration in range(iterations):
		for tile_id in range(heights.size()):
			var neighbors: PackedInt32Array = world.topology.get_neighbors(tile_id)
			if neighbors.is_empty():
				next_heights[tile_id] = heights[tile_id]
				continue

			var neighbor_sum: float = 0.0
			for neighbor_id in neighbors:
				neighbor_sum += heights[neighbor_id]
			var average: float = neighbor_sum / float(neighbors.size())
			next_heights[tile_id] = lerpf(heights[tile_id], average, weight)

		# Reuse both buffers on subsequent passes.
		var temporary: PackedFloat32Array = heights
		heights = next_heights
		next_heights = temporary

	world.tile_data.elevation = heights
	var modified := PackedInt32Array()
	for tile_id in range(heights.size()):
		if heights[tile_id] != original_heights[tile_id]:
			modified.append(tile_id)
	if not modified.is_empty():
		world.terrain.notify_elevation_changed(modified)
	return iterations





func initialize_plates(seed: int, plate_count: int = 24, continental_fraction: float = 0.35) -> void:
	if not is_ready():
		return
	plate_centers = TectonicPlateGenerator.generate(world, seed, plate_count, continental_fraction)
	world.notify_domain_all_changed(MapVisualization.MAP_CRUST)
	world.notify_domain_all_changed(MapVisualization.MAP_PLATES)


# Domain-level accessors for plate/crust information.
func get_plate_id(tile_id: int) -> int:
	if world == null or world.tile_data == null:
		return -1
	var ids: PackedInt32Array = world.tile_data.plate_id
	return ids[tile_id] if tile_id >= 0 and tile_id < ids.size() else -1


func get_crust_type(tile_id: int) -> int:
	if world == null or world.tile_data == null:
		return -1
	var types: PackedByteArray = world.tile_data.crust_type
	return types[tile_id] if tile_id >= 0 and tile_id < types.size() else -1


func set_crust_type(tile_id: int, type_id: int) -> void:
	if world == null or world.tile_data == null or type_id < 0 or type_id > 1:
		return
	if tile_id < 0 or tile_id >= world.tile_data.crust_type.size():
		return
	if world.tile_data.crust_type[tile_id] == type_id:
		return
	world.tile_data.crust_type[tile_id] = type_id
	world.notify_domain_tiles_changed(MapVisualization.MAP_CRUST, PackedInt32Array([tile_id]))


func set_plate_id(tile_id: int, new_plate_id: int) -> void:
	if world == null or world.tile_data == null or new_plate_id < 0:
		return
	if tile_id < 0 or tile_id >= world.tile_data.plate_id.size():
		return
	if world.tile_data.plate_id[tile_id] == new_plate_id:
		return
	world.tile_data.plate_id[tile_id] = new_plate_id
	world.notify_domain_tiles_changed(MapVisualization.MAP_PLATES, PackedInt32Array([tile_id]))


func to_save_dict() -> Dictionary:
	return {
		"plate_id": world.tile_data.plate_id,
		"crust_type": world.tile_data.crust_type,
		"plate_centers": plate_centers,
	}


# Empty arrays are valid and mean "plates not initialized yet".
func load_from_dict(saved: Dictionary) -> bool:
	if world == null or world.tile_data == null or world.topology == null:
		return false
	var saved_ids: Variant = saved.get("plate_id")
	var saved_types: Variant = saved.get("crust_type")
	var saved_centers: Variant = saved.get("plate_centers")
	if not saved_ids is PackedInt32Array \
	or not saved_types is PackedByteArray \
	or not saved_centers is PackedVector3Array:
		push_error("GeologySimulation.load_from_dict: missing or wrong-typed arrays")
		return false

	var ids: PackedInt32Array = saved_ids
	var types: PackedByteArray = saved_types
	var count: int = world.topology.get_tile_count()
	if (not ids.is_empty() and ids.size() != count) \
	or (not types.is_empty() and types.size() != count):
		push_error("GeologySimulation.load_from_dict: array size does not match tile count")
		return false

	world.tile_data.plate_id = ids
	world.tile_data.crust_type = types
	plate_centers = saved_centers
	return true

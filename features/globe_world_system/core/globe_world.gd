class_name GlobeWorld
extends RefCounted

# Renderer-independent, read-only geographic API.
# Game owns one instance. Map2D and Globe3D do not own world data.
# Positions are Vector3s on the reference sphere (world units).
# Tile IDs are indices into the shared GlobeTopology.

var topology: GlobeTopology
var terrain_generator: TerrainGenerator
var navigation: GlobeNavigation

# Sparse 3D spatial hash over normalized sphere directions.
# Keys are integer voxel IDs; values are tile IDs (not copied geometry).
# This is built ONCE when GlobeWorld is created.
var _spatial_bins: Dictionary = {}
var _bins_per_axis: int = 0
var _bin_width: float = 0.0


func _init(
		shared_topology: GlobeTopology,
		shared_terrain: TerrainGenerator,
		shared_navigation: GlobeNavigation
) -> void:
	topology = shared_topology
	terrain_generator = shared_terrain
	navigation = shared_navigation
	_build_spatial_index()


func get_tile_count() -> int:
	return topology.get_tile_count() if topology != null else 0


func has_tile(tile_id: int) -> bool:
	return tile_id >= 0 and tile_id < get_tile_count()


func get_tile_center(tile_id: int) -> Vector3:
	if not has_tile(tile_id):
		return Vector3.ZERO
	return topology.get_tile_center(tile_id)


func get_tile_neighbors(tile_id: int) -> PackedInt32Array:
	if not has_tile(tile_id):
		return PackedInt32Array()
	return topology.get_neighbors(tile_id)


# A light spatial index in direction space. Every point on the sphere
# is mapped to a cube voxel. Resolution grows approximately with sqrt(N),
# capped to avoid excessive Dictionary allocations at high frequencies.
func _build_spatial_index() -> void:
	_spatial_bins.clear()
	_bins_per_axis = 0
	if topology == null or topology.get_tile_count() == 0:
		return

	var count: int = topology.get_tile_count()
	_bins_per_axis = clampi(int(ceil(sqrt(float(count) / 6.0) / 4.0)), 4, 48)
	_bin_width = 2.0 / float(_bins_per_axis)

	for tile_id in range(count):
		var direction: Vector3 = topology.tile_centers[tile_id].normalized()
		var x: int = _bin_coordinate(direction.x)
		var y: int = _bin_coordinate(direction.y)
		var z: int = _bin_coordinate(direction.z)
		var key: int = _bin_key(x, y, z)
		var bucket: PackedInt32Array = _spatial_bins.get(key, PackedInt32Array())
		bucket.append(tile_id)
		_spatial_bins[key] = bucket


func _bin_coordinate(value: float) -> int:
	return clampi(int(floor((value + 1.0) / _bin_width)), 0, _bins_per_axis - 1)


func _bin_key(x: int, y: int, z: int) -> int:
	return (x * _bins_per_axis + y) * _bins_per_axis + z


func find_nearest_tile(world_position: Vector3) -> int:
	# Finds the EXACT closest tile CENTER, not merely an approximate voxel
	# candidate. Works on an arbitrary 3D vector, not just the sphere radius.
	# Typical queries only visit the current voxel and its immediate neighbors.
	if _bins_per_axis == 0 or world_position.length_squared() < 0.000001:
		return -1

	var direction: Vector3 = world_position.normalized()
	var ix: int = _bin_coordinate(direction.x)
	var iy: int = _bin_coordinate(direction.y)
	var iz: int = _bin_coordinate(direction.z)
	var best_tile: int = -1
	var best_distance_sq: float = INF

	# Expand cubic voxel shells. After each shell, use the minimum distance
	# to any UNSEARCHED voxel as a rigorous stopping bound.
	for radius in range(_bins_per_axis):
		var x_min: int = maxi(0, ix - radius)
		var y_min: int = maxi(0, iy - radius)
		var z_min: int = maxi(0, iz - radius)
		var x_max: int = mini(_bins_per_axis - 1, ix + radius)
		var y_max: int = mini(_bins_per_axis - 1, iy + radius)
		var z_max: int = mini(_bins_per_axis - 1, iz + radius)

		for x in range(x_min, x_max + 1):
			for y in range(y_min, y_max + 1):
				for z in range(z_min, z_max + 1):
					# Inner voxels were processed on previous iterations.
					if radius > 0 and maxi(maxi(absi(x - ix), absi(y - iy)), absi(z - iz)) < radius:
						continue
					var key: int = _bin_key(x, y, z)
					if not _spatial_bins.has(key):
						continue
					var bucket: PackedInt32Array = _spatial_bins[key]
					for tile_id in bucket:
						var candidate: Vector3 = topology.tile_centers[tile_id].normalized()
						var distance_sq: float = direction.distance_squared_to(candidate)
						if distance_sq < best_distance_sq:
							best_distance_sq = distance_sq
							best_tile = tile_id

		# The searched region is a box in [-1, 1]^3. Any unsearched
		# tile center is at least 'escape_distance' from the query.
		var escape_distance: float = INF
		if x_min > 0:
			escape_distance = minf(escape_distance, direction.x - (-1.0 + float(x_min) * _bin_width))
		if x_max < _bins_per_axis - 1:
			escape_distance = minf(escape_distance, (-1.0 + float(x_max + 1) * _bin_width) - direction.x)
		if y_min > 0:
			escape_distance = minf(escape_distance, direction.y - (-1.0 + float(y_min) * _bin_width))
		if y_max < _bins_per_axis - 1:
			escape_distance = minf(escape_distance, (-1.0 + float(y_max + 1) * _bin_width) - direction.y)
		if z_min > 0:
			escape_distance = minf(escape_distance, direction.z - (-1.0 + float(z_min) * _bin_width))
		if z_max < _bins_per_axis - 1:
			escape_distance = minf(escape_distance, (-1.0 + float(z_max + 1) * _bin_width) - direction.z)

		if best_tile >= 0 and best_distance_sq <= escape_distance * escape_distance:
			break

	return best_tile


func get_geographic_distance(a: Vector3, b: Vector3) -> float:
	# Great-circle distance in the same world units as topology.radius.
	# Returns -1 for invalid positions.
	if topology == null or a.length_squared() < 0.000001 or b.length_squared() < 0.000001:
		return -1.0
	var dot_ab: float = clampf(a.normalized().dot(b.normalized()), -1.0, 1.0)
	return topology.radius * acos(dot_ab)


func get_elevation(world_position: Vector3) -> float:
	# Meters above the generator's sea level; zero position is invalid.
	if terrain_generator == null or world_position.length_squared() < 0.000001:
		return NAN
	return terrain_generator.sample_elevation(world_position)


func get_terrain_color(world_position: Vector3) -> Color:
	if terrain_generator == null or world_position.length_squared() < 0.000001:
		return Color.TRANSPARENT
	return terrain_generator.sample_color(world_position)


func find_tile_path(start_tile_id: int, end_tile_id: int) -> PackedInt64Array:
	if navigation == null or not has_tile(start_tile_id) or not has_tile(end_tile_id):
		return PackedInt64Array()
	return navigation.find_path(start_tile_id, end_tile_id)

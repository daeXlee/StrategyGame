class_name WorldTerrain
extends RefCounted

# Owns elevation access, initial generation and sea-level calculations.
# Storage lives only in WorldTileData. GlobeWorld relays these signals.

signal elevation_changed(tile_ids: PackedInt32Array)
signal sea_level_changed(level_m: float)

var data: WorldTileData
var topology: GlobeTopology
var generator: TerrainGenerator
var sea_level_m: float = 0.0


func _init(shared_data: WorldTileData, shared_topology: GlobeTopology, shared_generator: TerrainGenerator) -> void:
	data = shared_data
	topology = shared_topology
	generator = shared_generator


func has_tile(tile_id: int) -> bool:
	return data != null and tile_id >= 0 and tile_id < data.elevation.size()


func initialize_elevation() -> void:
	if data == null or topology == null or generator == null:
		return
	var values := PackedFloat32Array()
	values.resize(topology.get_tile_count())
	for tile_id in range(values.size()):
		values[tile_id] = generator.sample_elevation(topology.tile_centers[tile_id])
	data.elevation = values
	# No per-tile signal during initial world construction.


func get_elevation(tile_id: int) -> float:
	return data.elevation[tile_id] if has_tile(tile_id) else NAN


func set_elevation(tile_id: int, height_m: float) -> void:
	if not has_tile(tile_id) or not is_finite(height_m):
		return
	if data.elevation[tile_id] == height_m:
		return
	data.elevation[tile_id] = height_m
	elevation_changed.emit(PackedInt32Array([tile_id]))


func notify_elevation_changed(tile_ids: PackedInt32Array) -> void:
	# For algorithms editing the packed elevation array in bulk.
	# Call exactly once after writing all changed values.
	if not tile_ids.is_empty():
		elevation_changed.emit(tile_ids)


func sample_base_elevation(world_position: Vector3) -> float:
	if generator == null or world_position.length_squared() < 0.000001:
		return NAN
	return generator.sample_elevation(world_position)


func set_sea_level(level_m: float) -> void:
	if not is_finite(level_m) or is_equal_approx(level_m, sea_level_m):
		return
	sea_level_m = level_m
	sea_level_changed.emit(level_m)


func is_underwater(tile_id: int) -> bool:
	return has_tile(tile_id) and data.elevation[tile_id] < sea_level_m


func get_ocean_fraction() -> float:
	if data == null or data.elevation.is_empty():
		return 0.0
	var submerged: int = 0
	for height in data.elevation:
		if height < sea_level_m:
			submerged += 1
	return float(submerged) / float(data.elevation.size())


func calibrate_ocean_fraction(target: float = 0.70) -> float:
	if data == null or data.elevation.is_empty():
		return sea_level_m
	var heights: PackedFloat32Array = data.elevation.duplicate()
	heights.sort()
	var index: int = clampi(
		int(floor(clampf(target, 0.0, 1.0) * float(heights.size()))), 
		0,
		heights.size() - 1
	)
	set_sea_level(heights[index])
	return sea_level_m


func to_save_dict() -> Dictionary:
	return {
		"elevation": data.elevation,
		"sea_level_m": sea_level_m,
	}


# Returns false and changes nothing if the saved data doesn't fit this world.
# Emits no signals. GlobeWorld invalidates colors once after the full load.
func load_from_dict(saved: Dictionary) -> bool:
	if data == null or topology == null:
		return false
	var saved_elevation: Variant = saved.get("elevation")
	if not saved_elevation is PackedFloat32Array:
		push_error("WorldTerrain.load_from_dict: missing elevation array")
		return false
	var elevation_array: PackedFloat32Array = saved_elevation
	if elevation_array.size() != topology.get_tile_count():
		push_error("WorldTerrain.load_from_dict: elevation has %d entries, world has %d tiles" % [
			elevation_array.size(), topology.get_tile_count()
		])
		return false
	data.elevation = elevation_array
	sea_level_m = float(saved.get("sea_level_m", 0.0))
	return true

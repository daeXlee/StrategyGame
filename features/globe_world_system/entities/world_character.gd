class_name WorldCharacter
extends RefCounted

signal changed

var current_tile_id: int = -1
var destination_tile_id: int = -1
var position: Vector3 = Vector3.ZERO  # Spherical world coordinates
var path: PackedInt64Array = PackedInt64Array()
var next_path_index: int = 0
var edge_progress: float = 0.0

# Seconds per tile edge. A simple speed for testing, independent of renderer.
var seconds_per_tile: float = 0.35


func place_at(tile_id: int, topology: GlobeTopology) -> void:
	current_tile_id = tile_id
	destination_tile_id = tile_id
	position = topology.tile_centers[tile_id]
	path = PackedInt64Array()
	next_path_index = 0
	edge_progress = 0.0
	changed.emit()


func follow_path(tile_ids: PackedInt64Array) -> void:
	path = tile_ids
	if path.is_empty():
		destination_tile_id = current_tile_id
		next_path_index = 0
		edge_progress = 0.0
		changed.emit()
		return
	# Requests begin at the character's current tile center.
	current_tile_id = int(path[0])
	next_path_index = 1
	edge_progress = 0.0
	destination_tile_id = int(path[path.size() - 1])
	changed.emit()


func advance(delta: float, topology: GlobeTopology) -> void:
	if next_path_index >= path.size() or seconds_per_tile <= 0.0:
		return
	var remaining: float = delta / seconds_per_tile
	while remaining > 0.0 and next_path_index < path.size():
		var left: float = 1.0 - edge_progress
		var step: float = minf(remaining, left)
		edge_progress += step
		remaining -= step
		var a: Vector3 = topology.tile_centers[int(path[next_path_index - 1])].normalized()
		var b: Vector3 = topology.tile_centers[int(path[next_path_index])].normalized()
		position = a.slerp(b, edge_progress).normalized() * topology.radius
		if edge_progress >= 1.0 - 1e-6:
			current_tile_id = int(path[next_path_index])
			next_path_index += 1
			edge_progress = 0.0
	if next_path_index >= path.size():
		path = PackedInt64Array()
		next_path_index = 0
	changed.emit()

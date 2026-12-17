class_name GlobeNavigation
extends RefCounted

# Graph-only A*: no Node3D, Camera3D, or renderer is required.
var topology: GlobeTopology
var astar: AStar3D = AStar3D.new()


func _init(shared_topology: GlobeTopology) -> void:
	topology = shared_topology
	if topology == null:
		push_error("GlobeNavigation requires topology")
		return

	var count: int = topology.get_tile_count()
	# Avoids repeated reallocation while adding every tile.
	astar.reserve_space(count)
	for tile_id in range(count):
		astar.add_point(tile_id, topology.tile_centers[tile_id])
	for tile_id in range(count):
		for neighbor in topology.neighbors[tile_id]:
			if neighbor > tile_id:
				astar.connect_points(tile_id, neighbor)


func find_path(start_tile_id: int, destination_tile_id: int) -> PackedInt64Array:
	if not astar.has_point(start_tile_id) or not astar.has_point(destination_tile_id):
		return PackedInt64Array()
	return astar.get_id_path(start_tile_id, destination_tile_id)

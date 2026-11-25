
class_name GlobeTopology
extends RefCounted

# Geographic geometry. No rendering or game logic.
var radius: float = 0.0
var frequency: int = 0

var vertices: PackedVector3Array
var tile_centers: PackedVector3Array

var faces: Array[PackedInt32Array] = []
var neighbors: Array[PackedInt32Array] = []


static func load_frequency(
	requested_frequency: int
) -> GlobeTopology:
	var path: String = (
        "res://features/globe_world_system/data/fullerene_%d/topology.json"
		% requested_frequency
	)

	var file := FileAccess.open(path, FileAccess.READ)

	if file == null:
		push_error("Cannot open topology: " + path)
		return null

	var parsed: Variant = JSON.parse_string(
		file.get_as_text()
	)

	if not parsed is Dictionary:
		push_error("Invalid topology JSON: " + path)
		return null

	var data: Dictionary = parsed
	var topology := GlobeTopology.new()

	topology.radius = float(data["radius"])
	topology.frequency = int(data["frequency"])

	# Load shared spherical vertices.
	for v in data["vertices"]:
		topology.vertices.append(
			Vector3(v[0], v[1], v[2])
		)

	# Load precomputed tile centers.
	for c in data["tile_centers"]:
		topology.tile_centers.append(
			Vector3(c[0], c[1], c[2])
		)

	# Load polygon vertex indices.
	for face in data["faces"]:
		topology.faces.append(
			PackedInt32Array(face)
		)

	# Load precomputed adjacency.
	for adjacent_tiles in data["neighbors"]:
		topology.neighbors.append(
			PackedInt32Array(adjacent_tiles)
		)

	# Basic integrity check.
	var count := topology.faces.size()

	if topology.tile_centers.size() != count \
	or topology.neighbors.size() != count:
		push_error("Topology arrays have different lengths")
		return null

	print(
		"GlobeTopology loaded: ",
		count,
		" tiles (frequency ",
		topology.frequency,
        ")"
	)
	return topology


func get_tile_count() -> int:
	return faces.size()


func get_tile_center(tile_id: int) -> Vector3:
	return tile_centers[tile_id]


func get_neighbors(tile_id: int) -> PackedInt32Array:
	return neighbors[tile_id]


func get_tile_vertices(tile_id: int) -> PackedVector3Array:
	var result := PackedVector3Array()

	for vertex_id in faces[tile_id]:
		result.append(vertices[vertex_id])

	return result

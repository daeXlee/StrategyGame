extends Node3D

# Reusable 3D globe renderer. Both the 2D map and the minimap obtain tile
# colors through GlobeWorld -> MapVisualization.

var view_state: GlobeViewState
var world: GlobeWorld
var topology: GlobeTopology

# Store geometry and per-tile vertex offsets for color-only updates.
# No geometry is regenerated when geography or map mode changes.
var _globe_arrays: Array = []
var _tile_vertex_offsets: PackedInt32Array = PackedInt32Array()

@onready var globe_mesh: MeshInstance3D = $GlobeMesh
@onready var globe_camera: Camera3D = $GlobeCamera


func setup(
	shared_view_state: GlobeViewState,
	shared_topology: GlobeTopology,
	shared_world: GlobeWorld
) -> void:
	if shared_view_state == null:
		push_error("Globe3D requires a GlobeViewState.")
		return
	if shared_topology == null:
		push_error("Globe3D requires a topology.")
		return
	if shared_world == null:
		push_error("Globe3D requires a GlobeWorld.")
		return

	if world != null and world.terrain_colors_changed.is_connected(_on_terrain_colors_changed):
		world.terrain_colors_changed.disconnect(_on_terrain_colors_changed)
	view_state = shared_view_state
	world = shared_world
	topology = shared_topology
	globe_mesh.mesh = _build_globe_mesh(shared_topology)

	var surface_material := StandardMaterial3D.new()
	surface_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface_material.vertex_color_use_as_albedo = true
	surface_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	globe_mesh.material_override = surface_material

	globe_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	globe_camera.size = shared_topology.radius * 2.4
	globe_camera.position = Vector3(0.0, 0.0, shared_topology.radius * 3.0)
	globe_camera.look_at(Vector3.ZERO, Vector3.UP)
	globe_camera.current = true

	if not view_state.orientation_changed.is_connected(_update_globe_orientation):
		view_state.orientation_changed.connect(_update_globe_orientation)
	_update_globe_orientation()
	if not world.terrain_colors_changed.is_connected(_on_terrain_colors_changed):
		world.terrain_colors_changed.connect(_on_terrain_colors_changed)


func _build_globe_mesh(topology: GlobeTopology) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	_tile_vertex_offsets.resize(topology.get_tile_count() + 1)

	for tile_id in range(topology.get_tile_count()):
		var face: PackedInt32Array = topology.faces[tile_id]
		var start: int = vertices.size()
		_tile_vertex_offsets[tile_id] = start
		var tile_color: Color = world.get_tile_color(tile_id)

		for vertex_id in face:
			vertices.append(topology.vertices[vertex_id])
			colors.append(tile_color)

		for i in range(1, face.size() - 1):
			indices.append(start)
			indices.append(start + i)
			indices.append(start + i + 1)

	_tile_vertex_offsets[topology.get_tile_count()] = vertices.size()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	_globe_arrays = arrays

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# The world reports only display changes; this renderer knows no geology.
# This is still a CPU vertex-color implementation, NOT the future GPU
# lookup-texture migration. The mesh upload remains a performance cost.
func _on_terrain_colors_changed(tile_ids: PackedInt32Array, all_tiles: bool) -> void:
	if world == null or _globe_arrays.is_empty():
		return
	var colors: PackedColorArray = _globe_arrays[Mesh.ARRAY_COLOR]
	if all_tiles:
		for tile_id in range(topology.get_tile_count()):
			var color: Color = world.get_tile_color(tile_id)
			for vertex_index in range(_tile_vertex_offsets[tile_id], _tile_vertex_offsets[tile_id + 1]):
				colors[vertex_index] = color
	else:
		for tile_id in tile_ids:
			if tile_id < 0 or tile_id >= topology.get_tile_count():
				continue
			var color: Color = world.get_tile_color(tile_id)
			for vertex_index in range(_tile_vertex_offsets[tile_id], _tile_vertex_offsets[tile_id + 1]):
				colors[vertex_index] = color
	_globe_arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _globe_arrays)
	globe_mesh.mesh = mesh


func _update_globe_orientation() -> void:
	if globe_mesh == null or view_state == null:
		return

	var east: Vector3 = view_state.east
	var north: Vector3 = view_state.north
	var center: Vector3 = view_state.center
	globe_mesh.basis = Basis(
		Vector3(east.x, north.x, center.x),
		Vector3(east.y, north.y, center.y),
		Vector3(east.z, north.z, center.z)
	)

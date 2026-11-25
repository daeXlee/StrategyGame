extends Node3D

# Reusable 3D globe renderer. It has no knowledge of the minimap, HUD,
# SubViewport, screen position, or UI size.
# Call setup() with the SAME GlobeViewState used by Map2D.

#const PREVIEW_FREQUENCY: int = 200

var view_state: GlobeViewState
@onready var globe_mesh: MeshInstance3D = $GlobeMesh
@onready var globe_camera: Camera3D = $GlobeCamera
var terrain_generator: TerrainGenerator



func setup(
	shared_view_state: GlobeViewState,
	shared_topology: GlobeTopology,
	shared_terrain_generator: TerrainGenerator
) -> void:
	view_state = shared_view_state
	terrain_generator = shared_terrain_generator

	if shared_topology == null:
		push_error("Globe3D requires a topology.")
		return
		
	if terrain_generator == null:
		push_error("Globe3D requires a terrain generator.")
		return

	globe_mesh.mesh = _build_globe_mesh(shared_topology)

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	globe_mesh.material_override = material

	globe_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	globe_camera.size = shared_topology.radius * 2.4
	globe_camera.position = Vector3(
		0.0, 0.0, shared_topology.radius * 3.0
	)
	globe_camera.look_at(Vector3.ZERO, Vector3.UP)
	globe_camera.current = true

	view_state.orientation_changed.connect(
		_update_globe_orientation
	)
	_update_globe_orientation()


func _build_globe_mesh(topology: GlobeTopology) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	for tile_id in range(topology.get_tile_count()):
		var face: PackedInt32Array = topology.faces[tile_id]
		var start: int = vertices.size()
		# Match Map2D's existing tile colors.
		var color: Color = terrain_generator.sample_color(
			topology.tile_centers[tile_id]
		)

		for vertex_id in face:
			vertices.append(topology.vertices[vertex_id])
			colors.append(color)

		for i in range(1, face.size() - 1):
			indices.append(start)
			indices.append(start + i)
			indices.append(start + i + 1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _update_globe_orientation() -> void:
	if globe_mesh == null or view_state == null:
		return

	# Same local view frame as Map2D. Preserve original basis construction.
	var east: Vector3 = view_state.east
	var north: Vector3 = view_state.north
	var center: Vector3 = view_state.center
	globe_mesh.basis = Basis(
		Vector3(east.x, north.x, center.x),
		Vector3(east.y, north.y, center.y),
		Vector3(east.z, north.z, center.z)
	)

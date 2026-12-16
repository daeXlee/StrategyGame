class_name Globe3D
extends Node3D

# Reusable 3D globe renderer for the minimap. It has no knowledge of the HUD,
# SubViewport size, or screen position. Call setup() with the SAME
# GlobeViewState used by Map2D.
#
# The mesh is a latitude/longitude grid whose vertex colors come from the
# terrain generator, so its cost does not depend on the number of tiles.
# The SubViewport renders only when the orientation changes.

const LATITUDE_SEGMENTS: int = 128
const LONGITUDE_SEGMENTS: int = 256

@onready var globe_mesh: MeshInstance3D = $GlobeMesh
@onready var globe_camera: Camera3D = $GlobeCamera

var view_state: GlobeViewState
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

	globe_mesh.mesh = _build_globe_mesh(shared_topology.radius)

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

	var sub_viewport := get_viewport() as SubViewport
	if sub_viewport != null:
		# A resized render target comes back blank until it renders again.
		sub_viewport.size_changed.connect(_request_render)

	view_state.orientation_changed.connect(_update_globe_orientation)
	_update_globe_orientation()


func _build_globe_mesh(radius: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var columns: int = LONGITUDE_SEGMENTS + 1

	# The first and last column share positions (and therefore colors), so
	# there is no visible seam.
	for row in range(LATITUDE_SEGMENTS + 1):
		var polar: float = PI * float(row) / float(LATITUDE_SEGMENTS)
		var ring_radius: float = sin(polar)
		var y: float = cos(polar)
		for column in range(columns):
			var azimuth: float = TAU * float(column) / float(LONGITUDE_SEGMENTS)
			var direction := Vector3(
				ring_radius * cos(azimuth), y, ring_radius * sin(azimuth)
			)
			vertices.append(direction * radius)
			colors.append(terrain_generator.sample_color(direction))

	for row in range(LATITUDE_SEGMENTS):
		for column in range(LONGITUDE_SEGMENTS):
			var top_left: int = row * columns + column
			var bottom_left: int = top_left + columns
			indices.append(top_left)
			indices.append(bottom_left)
			indices.append(top_left + 1)
			indices.append(top_left + 1)
			indices.append(bottom_left)
			indices.append(bottom_left + 1)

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
	_request_render()


# Renders the minimap once. The SubViewport switches itself back to disabled
# afterwards, so idle frames cost nothing.
func _request_render() -> void:
	var sub_viewport := get_viewport() as SubViewport
	if sub_viewport != null:
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

class_name TerrainRenderer
extends Node2D

@onready var hover_outline: MeshInstance2D = $HoverOutline
@onready var selection_overlay: MeshInstance2D = $SelectionOverlay 

var terrain_generator: TerrainGenerator
var topology: GlobeTopology
var tiles_per_chunk: int = 256
var max_cached_chunks: int = 128
var chunk_tile_ids: Array[PackedInt32Array] = []
var chunk_cap_centers := PackedVector3Array()
var chunk_cap_radii := PackedFloat32Array()
var chunk_nodes: Dictionary = {}  # chunk ID -> MeshInstance2D
var last_used: Dictionary = {}  # chunk ID -> last-use counter
var usage_counter: int = 0


func initialize(
	shared_terrain_generator: TerrainGenerator,
	shared_topology: GlobeTopology,
	shared_material: ShaderMaterial,
	chunk_size: int,
	cache_limit: int
) -> void:
	terrain_generator = shared_terrain_generator
	topology = shared_topology
	tiles_per_chunk = chunk_size
	max_cached_chunks = cache_limit
	material = shared_material
	_build_chunk_index()
	_set_render_size()


func get_chunk_count() -> int:
	return chunk_tile_ids.size()


func update_visible_chunks(
	center: Vector3,
	viewport_size: Vector2,
	camera_zoom: Vector2,
	tile_spacing: float,
	overscan_tiles: float
) -> void:
	# Conservative circular outer bound for the screen rectangle.
	var view_size: Vector2 = viewport_size / camera_zoom
	var planar_radius: float = 0.5 * view_size.length()
	planar_radius += tile_spacing * overscan_tiles

	# The front orthographic hemisphere maps into a disk of radius R.
	var view_angle: float = asin(clampf(
		planar_radius / topology.radius, 0.0, 1.0
	))

	var wanted: Dictionary = {}
	for chunk_id in range(chunk_tile_ids.size()):
		var threshold_angle: float = minf(
			PI, view_angle + chunk_cap_radii[chunk_id]
		)
		if center.dot(chunk_cap_centers[chunk_id]) < cos(threshold_angle):
			continue

		wanted[chunk_id] = true
		usage_counter += 1
		last_used[chunk_id] = usage_counter

		if not chunk_nodes.has(chunk_id):
			_create_chunk_mesh(chunk_id)
		var node: MeshInstance2D = chunk_nodes[chunk_id]
		node.visible = true

	# Hide nonvisible chunks. They stay in the cache for later reuse.
	for chunk_id in chunk_nodes.keys():
		if not wanted.has(chunk_id):
			var node: MeshInstance2D = chunk_nodes[chunk_id]
			node.visible = false

	_evict_inactive_chunks(wanted)


func update_hover(tile_id: int) -> void:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var face: PackedInt32Array = topology.faces[tile_id]
	
	for vertex_id in face:
		var p: Vector3 = topology.vertices[vertex_id]
		vertices.append(Vector2(p.x, p.y))
		uvs.append(Vector2(p.z, 0.0))
		colors.append(Color.YELLOW)
	
	for i in range(vertices.size()):
		indices.append(i)
		indices.append((i + 1) % vertices.size())
	
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	hover_outline.mesh = mesh


func clear_hover() -> void:
	hover_outline.mesh = null


func update_selection(tile_id: int) -> void:
	var vertices := PackedVector2Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var face: PackedInt32Array = topology.faces[tile_id]
	var start: int = vertices.size()

	for vertex_id in face:
		var p: Vector3 = topology.vertices[vertex_id]
		vertices.append(Vector2(p.x, p.y))
		uvs.append(Vector2(p.z, 0.0))
		colors.append(Color.YELLOW * Color(1, 1, 1, 0.3))

	for i in range(1, face.size() - 1):
		indices.append(start)
		indices.append(start + i)
		indices.append(start + i + 1)
	
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	selection_overlay.mesh = mesh


func clear_selection() -> void:
	selection_overlay.mesh = null


func _build_chunk_index() -> void:
	# Partition tile adjacency with BFS: compact geographic neighborhoods.
	# No per-tile scene nodes and no polygon meshes built at this stage.
	chunk_tile_ids.clear()
	chunk_cap_centers.clear()
	chunk_cap_radii.clear()
	var count: int = topology.get_tile_count()
	var assigned := PackedByteArray()
	assigned.resize(count)
	assigned.fill(0)

	for seeds in range(count):
		if assigned[seeds] != 0:
			continue

		var members := PackedInt32Array()
		var pending := PackedInt32Array([seeds])
		var head: int = 0
		assigned[seeds] = 1

		while head < pending.size() and members.size() < tiles_per_chunk:
			var tile_id: int = pending[head]
			head += 1
			members.append(tile_id)

			for neighbor in topology.neighbors[tile_id]:
				if members.size() + (pending.size() - head) >= tiles_per_chunk:
					break
				if assigned[neighbor] == 0:
					assigned[neighbor] = 1
					pending.append(neighbor)

		# All assigned IDs have been appended to members: BFS does not
		# enqueue more tiles than the per-chunk capacity.
		chunk_tile_ids.append(members)

		# Spherical-cap bounds include ALL polygon corners of ALL tiles.
		var sum_direction := Vector3.ZERO
		for tile_id in members:
			sum_direction += topology.tile_centers[tile_id].normalized()
		var cap_center: Vector3 = sum_direction.normalized()
		if cap_center.length_squared() < 0.5:
			cap_center = topology.tile_centers[members[0]].normalized()

		var minimum_dot: float = 1.0
		for tile_id in members:
			for vertex_id in topology.faces[tile_id]:
				var corner: Vector3 = topology.vertices[vertex_id].normalized()
				minimum_dot = minf(minimum_dot, cap_center.dot(corner))

		chunk_cap_centers.append(cap_center)
		chunk_cap_radii.append(acos(clampf(minimum_dot, -1.0, 1.0)))


func _create_chunk_mesh(chunk_id: int) -> void:
	var mesh_vertices := PackedVector2Array()
	var mesh_uvs := PackedVector2Array()
	var mesh_colors := PackedColorArray()
	var indices := PackedInt32Array()

	for tile_id in chunk_tile_ids[chunk_id]:
		var face: PackedInt32Array = topology.faces[tile_id]
		var start: int = mesh_vertices.size()
		# One terrain sample per tile: cheap first milestone.
		# Each tile gets a color from the same continuous spherical field.
		var color: Color = terrain_generator.sample_color(topology.tile_centers[tile_id])

		for vertex_id in face:
			var p: Vector3 = topology.vertices[vertex_id]
			# Packing convention: sphere (x,y,z) -> VERTEX.xy + UV.x.
			mesh_vertices.append(Vector2(p.x, p.y))
			mesh_uvs.append(Vector2(p.z, 0.0))
			mesh_colors.append(color)

		for i in range(1, face.size() - 1):
			indices.append(start)
			indices.append(start + i)
			indices.append(start + i + 1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = mesh_vertices
	arrays[Mesh.ARRAY_TEX_UV] = mesh_uvs
	arrays[Mesh.ARRAY_COLOR] = mesh_colors
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_FLAG_USE_2D_VERTICES
	)
		
	var chunk := MeshInstance2D.new()
	chunk.name = "Chunk_%d" % chunk_id
	chunk.mesh = mesh
	chunk.use_parent_material = true
	add_child(chunk)
	chunk.position = Vector2.ZERO
	
	# Shader-projected geometry does not fit the original mesh's 2D AABB.
	# A conservative whole-globe bound prevents false engine culling.
	var r: float = topology.radius
	RenderingServer.canvas_item_set_custom_rect(
		chunk.get_canvas_item(), true,
		Rect2(-r, -r, 2.0 * r, 2.0 * r)
	)
	chunk_nodes[chunk_id] = chunk


func _evict_inactive_chunks(wanted: Dictionary) -> void:
	# Optional bounded cache: don't delete a currently visible chunk.
	while chunk_nodes.size() > max_cached_chunks:
		var oldest_id: int = -1
		var oldest_tick: int = 9223372036854775807
		for key in chunk_nodes.keys():
			var id: int = int(key)
			if wanted.has(id):
				continue
			var tick: int = int(last_used.get(id, 0))
			if tick < oldest_tick:
				oldest_tick = tick
				oldest_id = id
		if oldest_id < 0:
			break  # All cached chunks are needed for the current view.
		var old_node: MeshInstance2D = chunk_nodes[oldest_id]
		chunk_nodes.erase(oldest_id)
		last_used.erase(oldest_id)
		old_node.queue_free()


func _set_render_size() -> void:
	var r: float = topology.radius
	RenderingServer.canvas_item_set_custom_rect(
		hover_outline.get_canvas_item(),
		true,
		Rect2(-r, -r, 2.0 * r, 2.0 * r)
	)
	
	RenderingServer.canvas_item_set_custom_rect(
		selection_overlay.get_canvas_item(),
		true,
		Rect2(-r, -r, 2.0 * r, 2.0 * r)
	)

class_name TerrainRenderer
extends Node2D

@onready var hover_outline: MeshInstance2D = $HoverOutline
@onready var selection_overlay: MeshInstance2D = $SelectionOverlay

var world: GlobeWorld
var topology: GlobeTopology
var tiles_per_chunk: int = 256
var max_cached_chunks: int = 128
var chunk_tile_ids: Array[PackedInt32Array] = []
var chunk_cap_centers := PackedVector3Array()
var chunk_cap_radii := PackedFloat32Array()
var chunk_nodes: Dictionary = {}  # chunk ID -> MeshInstance2D
var last_used: Dictionary = {}  # chunk ID -> last-use counter
var usage_counter: int = 0

# Visualization changes are handled here, never in Map2D.
# tile_to_chunk gives O(1) lookup for a changed tile.
var tile_to_chunk: PackedInt32Array = PackedInt32Array()
var dirty_chunks: Dictionary = {} # Cached but hidden meshes updated lazily.

func initialize(
	globe_world: GlobeWorld,
	shared_topology: GlobeTopology,
	shared_material: ShaderMaterial,
	chunk_size: int,
	cache_size: int
) -> void:
	assert(globe_world != null, "TerrainRenderer requires a GlobeWorld.")
	assert(shared_topology != null, "TerrainRenderer requires a GlobeTopology.")
	assert(shared_material != null, "TerrainRenderer requires a ShaderMaterial.")
	if world != null and world.terrain_colors_changed.is_connected(_on_terrain_colors_changed):
		world.terrain_colors_changed.disconnect(_on_terrain_colors_changed)
	world = globe_world
	topology = shared_topology
	tiles_per_chunk = chunk_size
	max_cached_chunks = cache_size
	material = shared_material
	_build_chunk_index()
	_set_render_size()
	if not world.terrain_colors_changed.is_connected(_on_terrain_colors_changed):
		world.terrain_colors_changed.connect(_on_terrain_colors_changed)

func get_chunk_count() -> int:
	return chunk_tile_ids.size()

func update_visible_chunks(
	center: Vector3,
	viewport_size: Vector2,
	camera_zoom: Vector2,
	tile_spacing: float,
	overscan_tiles: float
) -> void:
	var view_size: Vector2 = viewport_size / camera_zoom
	var planar_radius: float = 0.5 * view_size.length()
	planar_radius += tile_spacing * overscan_tiles
	var view_angle: float = asin(clampf(planar_radius / topology.radius, 0.0, 1.0))

	var wanted: Dictionary = {}
	for chunk_id in range(chunk_tile_ids.size()):
		var threshold_angle: float = minf(PI, view_angle + chunk_cap_radii[chunk_id])
		if center.dot(chunk_cap_centers[chunk_id]) < cos(threshold_angle):
			continue

		wanted[chunk_id] = true
		usage_counter += 1
		last_used[chunk_id] = usage_counter

		if not chunk_nodes.has(chunk_id):
			_create_chunk_mesh(chunk_id)
		elif dirty_chunks.has(chunk_id):
			_refresh_chunk_colors(chunk_id)
		var node: MeshInstance2D = chunk_nodes[chunk_id]
		node.visible = true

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
	chunk_tile_ids.clear()
	chunk_cap_centers.clear()
	chunk_cap_radii.clear()
	var count: int = topology.get_tile_count()
	tile_to_chunk.resize(count)
	tile_to_chunk.fill(-1)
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

		var new_chunk_id: int = chunk_tile_ids.size()
		chunk_tile_ids.append(members)
		for tile_id in members:
			tile_to_chunk[tile_id] = new_chunk_id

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

# The mesh construction path is shared between initial creation and recoloring.
# Geometry remains unchanged by the world systems; the current CPU-color
# renderer uploads a replacement mesh only when its visual colors are dirty.
func _build_chunk_mesh(chunk_id: int) -> ArrayMesh:
	var mesh_vertices := PackedVector2Array()
	var mesh_uvs := PackedVector2Array()
	var mesh_colors := PackedColorArray()
	var indices := PackedInt32Array()

	for tile_id in chunk_tile_ids[chunk_id]:
		var face: PackedInt32Array = topology.faces[tile_id]
		var start: int = mesh_vertices.size()
		var color: Color = world.get_tile_color(tile_id)

		for vertex_id in face:
			var p: Vector3 = topology.vertices[vertex_id]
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

	return mesh


func _create_chunk_mesh(chunk_id: int) -> void:
	var mesh: ArrayMesh = _build_chunk_mesh(chunk_id)

	var chunk := MeshInstance2D.new()
	chunk.name = "Chunk_%d" % chunk_id
	chunk.mesh = mesh
	chunk.use_parent_material = true
	add_child(chunk)
	chunk.position = Vector2.ZERO

	var r: float = topology.radius
	RenderingServer.canvas_item_set_custom_rect(
		chunk.get_canvas_item(), true,
		Rect2(-r, -r, 2.0 * r, 2.0 * r)
	)
	chunk_nodes[chunk_id] = chunk
	dirty_chunks.erase(chunk_id)


func _refresh_chunk_colors(chunk_id: int) -> void:
	if not chunk_nodes.has(chunk_id):
		return
	var node: MeshInstance2D = chunk_nodes[chunk_id]
	node.mesh = _build_chunk_mesh(chunk_id)
	dirty_chunks.erase(chunk_id)


# A color notification never rebuilds meshes synchronously. Rebuilding hundreds
# of visible chunks in a signal callback caused a main-thread stall.
# The previous visibility/chunk-building path is left unchanged.
func _on_terrain_colors_changed(tile_ids: PackedInt32Array, all_tiles: bool) -> void:
	if all_tiles:
		for chunk_id in chunk_nodes.keys():
			dirty_chunks[chunk_id] = true
	else:
		for tile_id in tile_ids:
			if tile_id < 0 or tile_id >= tile_to_chunk.size():
				continue
			var chunk_id: int = tile_to_chunk[tile_id]
			if chunk_nodes.has(chunk_id):
				dirty_chunks[chunk_id] = true


# Refresh cached visible chunks incrementally, so a global map-mode/sea-level
# change cannot reconstruct all their meshes in a single frame. Hidden chunks
# stay dirty and refresh when visible, also incrementally.
func _process(_delta: float) -> void:
	if dirty_chunks.is_empty():
		return
	var frame_start_us: int = Time.get_ticks_usec()
	var refreshed: int = 0
	for chunk_id in dirty_chunks.keys():
		if not chunk_nodes.has(chunk_id):
			dirty_chunks.erase(chunk_id)
			continue
		var node: MeshInstance2D = chunk_nodes[chunk_id]
		if not node.visible:
			continue
		_refresh_chunk_colors(int(chunk_id))
		refreshed += 1
		# The time budget is checked between meshes. A single mesh creation
		# cannot be interrupted, but this prevents hundreds in one frame.
		if refreshed >= 4 or Time.get_ticks_usec() - frame_start_us >= 3000:
			break


func _evict_inactive_chunks(wanted: Dictionary) -> void:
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
			break
		var old_node: MeshInstance2D = chunk_nodes[oldest_id]
		chunk_nodes.erase(oldest_id)
		last_used.erase(oldest_id)
		dirty_chunks.erase(oldest_id)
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

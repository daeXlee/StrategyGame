class_name Map2DEntities
extends Node2D

# Visual-only component. No pathfinding or simulation here.
@onready var character_sprite: Sprite2D = $CharacterSprite

var topology: GlobeTopology
var view_state: GlobeViewState
var character: WorldCharacter
var tile_spacing: float = 0.0
var marker_color: Color = Color(1.0, 0.77, 0.28, 0.95)


func setup(
	shared_topology: GlobeTopology,
	shared_view_state: GlobeViewState,
	shared_character: WorldCharacter,
	spacing: float
) -> void:
	topology = shared_topology
	view_state = shared_view_state
	character = shared_character
	tile_spacing = spacing
	# Keep the icon sized relative to one tile in world coordinates.
	if character_sprite.texture != null:
		var source_width: float = float(maxi(character_sprite.texture.get_width(), character_sprite.texture.get_height()))
		character_sprite.scale = Vector2.ONE * (tile_spacing * 0.75 / source_width)
	character.changed.connect(refresh)
	refresh()


func refresh() -> void:
	if topology == null or character == null or view_state == null:
		return
	character_sprite.visible = Map2DProjection.visible(character.position, view_state)
	if character_sprite.visible:
		character_sprite.position = Map2DProjection.project(character.position, view_state)
	queue_redraw()


func _draw() -> void:
	if topology == null or character == null or view_state == null:
		return
	var previous_visible: bool = false
	var previous_screen: Vector2 = Vector2.ZERO
	for i in range(character.next_path_index, character.path.size()):
		var tile_id: int = int(character.path[i])
		var world_position: Vector3 = topology.tile_centers[tile_id]
		var is_visible: bool = Map2DProjection.visible(world_position, view_state)
		if is_visible:
			var p: Vector2 = Map2DProjection.project(world_position, view_state)
			if previous_visible:
				draw_line(previous_screen, p, Color(1.0, 0.85, 0.4, 0.55), tile_spacing * 0.07, true)
			_draw_star(p, tile_spacing * 0.22)
			previous_screen = p
		previous_visible = is_visible


func _draw_star(p: Vector2, outer_radius: float) -> void:
	var star := PackedVector2Array()
	for j in range(10):
		var angle: float = -PI * 0.5 + float(j) * PI / 5.0
		var r: float = outer_radius if j % 2 == 0 else outer_radius * 0.42
		star.append(p + Vector2(cos(angle), sin(angle)) * r)
	draw_colored_polygon(star, marker_color)

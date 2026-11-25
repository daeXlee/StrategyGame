
extends Control

var view_state: GlobeViewState
var north_pole: Vector3
var bearing: float = 0.0
var has_north_direction: bool = true


func setup(state: GlobeViewState, pole: Vector3) -> void:
	view_state = state
	north_pole = pole.normalized()

	view_state.orientation_changed.connect(update_bearing)
	update_bearing()


func update_bearing() -> void:
	var center: Vector3 = view_state.center

	# Project the direction toward north onto the
	# tangent plane at the current viewing center.
	var direction: Vector3 = north_pole - center * north_pole.dot(center)

	has_north_direction = direction.length_squared() > 0.000001

	if has_north_direction:
		direction = direction.normalized()

		bearing = atan2(
			direction.dot(view_state.east),
			direction.dot(view_state.north)
		)

	queue_redraw()


func _draw() -> void:
	var pivot := size * 0.5

	draw_set_transform(pivot, bearing)

	# Red tip: geographic north.
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(0, -20),
			Vector2(-10, 0),
			Vector2(0, -4),
			Vector2(10, 0)
		]),
		Color("#D94A45")
	)

	# Black tip: geographic south.
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-10, 0),
			Vector2(0, 4),
			Vector2(10, 0),
			Vector2(0, 20)
		]),
		Color("#252A30")
	)

	draw_set_transform(Vector2.ZERO, 0.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if has_north_direction and view_state != null:
				view_state.set_roll(
					view_state.roll_degrees + rad_to_deg(bearing)
				)
				accept_event()


class_name GlobeViewState
extends RefCounted

signal orientation_changed

var orientation: Quaternion = Quaternion.IDENTITY
var roll_degrees: float = 0.0

var center: Vector3:
	get:
		return (orientation * Vector3.RIGHT).normalized()

var east: Vector3:
	get:
		return (orientation * Vector3.BACK).normalized()

var north: Vector3:
	get:
		return (orientation * Vector3.UP).normalized()


# Geographic movement (dragging and arrow keys).
func rotate(axis: Vector3, angle: float) -> void:
	if axis.length_squared() < 1e-20:
		return

	var delta := Quaternion(axis.normalized(), angle)
	orientation = (delta * orientation).normalized()

	orientation_changed.emit()


# Rotate around the current viewing center.
# Called only by the rotation slider.
func set_roll(degrees: float) -> void:
	var difference: float = deg_to_rad(
		degrees - roll_degrees
	)

	roll_degrees = degrees

	var delta := Quaternion(center, difference)
	orientation = (delta * orientation).normalized()

	orientation_changed.emit()

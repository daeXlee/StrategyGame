class_name HoverOverlay
extends Node2D


@export var color: Color = Color.YELLOW
@export var width: int = 2
var points: PackedVector2Array = []


func _draw() -> void:
	if points.size() >= 2:
		draw_polyline(points, color, width)


func redraw(points: PackedVector2Array, color: Color = Color.YELLOW, width: int = 2) -> void:
	self.points = points
	self.color = color
	self.width = width
	queue_redraw()

class_name UnitRenderer
extends Node


@onready var units_container: Node2D = $Units


func create_unit_visual(unit: Unit) -> void:
	units_container.add_child(unit)
	print("Unit parent: ", unit.get_parent())
	print("unit visible: ", unit.visible)
	print("unit position: ", unit.position)


func remove_unit_visual(unit: Unit) -> void:
	units_container.remove_child(unit)
	unit.queue_free()


func update_unit_position(unit: Unit, position: Vector2) -> void:
	unit.position = position
	print("unit position: ", unit.position)

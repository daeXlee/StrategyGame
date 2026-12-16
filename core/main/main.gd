extends Node2D

@onready var unit_system: UnitSystem = $UnitSystem
@onready var globe_system: GlobeWorldSystem = $GlobeWorldSystem

const SCOUT_DATA: UnitData = preload("res://features/unit_system/resources/units/scout.tres")

# TODO: Store Game State in a separate script
var hovered_tile: int = -1
var selected_tile: int = -1
var selected_unit: Unit = null
var moving_unit: Unit = null

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	_init_game()


func _init_game() -> void:
	# TODO: Setup DI, Initialize Systems
	globe_system.initialize()
	globe_system.tile_hovered.connect(_on_tile_hovered)
	globe_system.tile_clicked.connect(_on_tile_clicked)
	globe_system.entity_movement_finished.connect(_on_entity_movement_finished)
	unit_system.unit_moved.connect(_on_unit_moved)
	
	GameManager.start_game()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("end_turn"):
		_try_end_turn()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		_spawn_scout_at(globe_system.get_tile(get_global_mouse_position()))


func _try_end_turn() -> void:
	if _is_input_locked():
		return
	GameManager.end_turn()


func _on_turn_started() -> void:
	_update_path_preview()


func _on_tile_clicked(tile_id: int) -> void:
	var clicked_unit: Unit = null
	if tile_id >= 0:
		clicked_unit = unit_system.get_unit_at(tile_id)
	
	# Already selected unit: deselect
	if clicked_unit != null and clicked_unit == selected_unit:
		_clear_selection()
		return
	
	# Another Unit: Select it
	if clicked_unit != null:
		_select_unit(clicked_unit)
		return
	
	# Empty tile with an unit selected: execute move unit
	if selected_unit != null and tile_id >= 0:
		_execute_unit_move(selected_unit, tile_id)
		return
	
	# Off-globe click, or nothing selected
	_clear_selection()


func _on_tile_hovered(tile_id: int) -> void:
	hovered_tile = tile_id
	_update_path_preview()


func _on_unit_moved(unit: Unit, path: PackedInt64Array) -> void:
	globe_system.move_entity(unit, path)
	if unit == selected_unit:
		selected_tile = unit.tile_id
		globe_system.update_selection(selected_tile)
		_update_path_preview()


func _execute_unit_move(unit: Unit, to_tile: int) -> void:
	var route: PackedInt64Array = globe_system.find_path(unit.tile_id, to_tile)
	if route.size() < 2:
		return
	
	var walked: PackedInt64Array = unit_system.move_unit_along_path(unit, route)
	if walked.is_empty():
		print("Cannot move: no movement left or no free tile within range")


func _on_entity_movement_finished(entity: Node2D) -> void:
	if entity != moving_unit:
		return
	moving_unit = null
	if selected_unit != null and entity == selected_unit:
		selected_tile = selected_unit.tile_id
		globe_system.update_selection(selected_tile)
	_update_path_preview()


func _select_unit(unit: Unit) -> void:
	if selected_unit:
		selected_unit.set_selected(false)
	selected_unit = unit
	selected_unit.set_selected(true)
	selected_tile = unit.tile_id
	globe_system.update_selection(selected_tile)
	_update_path_preview()


func _clear_selection() -> void:
	if selected_unit:
		selected_unit.set_selected(false)
	selected_unit = null
	selected_tile = -1
	globe_system.update_selection()
	globe_system.clear_path()


# Shows the route from the selected unit to the hovered tile.
# Solid part = reachable this turn, faded part = beyond remaining movement.
func _update_path_preview() -> void:
	if _is_input_locked() \
	or selected_unit == null \
	or hovered_tile < 0 \
	or hovered_tile == selected_unit.tile_id:
		globe_system.clear_path()
		return

	var route: PackedInt64Array = globe_system.find_path(selected_unit.tile_id, hovered_tile)
	if route.size() < 2:
		globe_system.clear_path()
		return

	var steps: int = unit_system.get_reachable_steps(selected_unit, route)
	globe_system.show_path(route, steps)


func _is_input_locked() -> bool:
	return moving_unit != null


# TODO: TEMP for testing
func _spawn_scout_at(tile_id: int) -> void:
	if tile_id < 0:
		print("Cannot Spawn Unit: Not a tile")
		return
	if unit_system.get_unit_at(tile_id) != null:
		print("Cannot Spawn Unit: Tile Already Has Unit")
		return
	
	var unit: Unit = unit_system.spawn_unit(SCOUT_DATA, 0, tile_id)
	if unit != null:
		globe_system.add_entity(unit)

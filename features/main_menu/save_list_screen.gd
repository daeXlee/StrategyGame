extends Control

# Lists save slots, newest first. The rows are built in code because the
# list is dynamic; the static layout lives in slot_list_screen.tscn.
@onready var slot_list: VBoxContainer = $CenterContainer/Panel/Content/Scroll/SlotList
@onready var empty_label: Label = $CenterContainer/Panel/Content/EmptyLabel
@onready var status_label: Label = $CenterContainer/Panel/Content/StatusLabel
@onready var back_button: Button = $CenterContainer/Panel/Content/BackButton

var _confirm_dialog: ConfirmationDialog
var _slot_pending_delete: String = ""


func _ready() -> void:
	back_button.pressed.connect(_on_back_pressed)

	_confirm_dialog = ConfirmationDialog.new()
	_confirm_dialog.confirmed.connect(_on_delete_confirmed)
	add_child(_confirm_dialog)

	_refresh()


func _refresh() -> void:
	for child in slot_list.get_children():
		slot_list.remove_child(child)
		child.queue_free()

	var readable: Array[Dictionary] = []
	var unreadable: Array[String] = []
	for slot: String in SaveService.list_slots():
		var summary: Dictionary = SaveService.read_summary(slot)
		if summary.is_empty():
			unreadable.append(slot)
		else:
			readable.append(summary)

	readable.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["saved_at_unix"] > b["saved_at_unix"]
	)

	for summary in readable:
		_add_row(summary["slot"], "%s  |  Turn %d  |  %s" % [
			summary["slot"], summary["turn"], _format_time(summary["saved_at_unix"])
		], true)
	for slot in unreadable:
		_add_row(slot, "%s  |  unreadable" % slot, false)

	empty_label.visible = slot_list.get_child_count() == 0


func _add_row(slot: String, text: String, can_load: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	if can_load:
		var load_button := Button.new()
		load_button.text = "Load"
		load_button.custom_minimum_size = Vector2(80, 40)
		load_button.pressed.connect(_on_load_pressed.bind(slot))
		row.add_child(load_button)

	var delete_button := Button.new()
	delete_button.text = "Delete"
	delete_button.custom_minimum_size = Vector2(80, 40)
	delete_button.pressed.connect(_on_delete_pressed.bind(slot))
	row.add_child(delete_button)

	slot_list.add_child(row)


# saved_at_unix is UTC; shift it by the system's offset to show local time.
func _format_time(unix_time: int) -> String:
	if unix_time <= 0:
		return "unknown date"
	var offset_seconds: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	return Time.get_datetime_string_from_unix_time(unix_time + offset_seconds, true)


func _on_load_pressed(slot: String) -> void:
	status_label.text = ""
	if not GameManager.load_game(slot):
		status_label.text = "Could not read save '%s'." % slot
		_refresh()


func _on_delete_pressed(slot: String) -> void:
	_slot_pending_delete = slot
	_confirm_dialog.dialog_text = "Delete save '%s'? This cannot be undone." % slot
	_confirm_dialog.popup_centered()


func _on_delete_confirmed() -> void:
	if _slot_pending_delete.is_empty():
		return
	var result: Error = SaveService.delete_save(_slot_pending_delete)
	if result != OK:
		status_label.text = "Could not delete '%s' (%s)." % [_slot_pending_delete, error_string(result)]
	else:
		status_label.text = ""
	_slot_pending_delete = ""
	_refresh()


func _on_back_pressed() -> void:
	GameManager.change_scene(GameManager.MAIN_MENU_SCENE_PATH)

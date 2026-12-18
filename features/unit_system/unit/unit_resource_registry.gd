class_name UnitResourceRegistry
extends RefCounted

# Maps UnitData.unit_name -> UnitData by scanning UNIT_DATA_DIR once, on first use.
# Add a new unit type by dropping a UnitData .tres into that folder.

const UNIT_DATA_DIR: String = "res://features/unit_system/resources/units"

static var _by_name: Dictionary[String, UnitData] = {}
static var _is_loaded: bool = false


static func get_unit_data(unit_name: String) -> UnitData:
	_ensure_loaded()
	return _by_name.get(unit_name)


static func _ensure_loaded() -> void:
	if _is_loaded:
		return
	_is_loaded = true

	for file_name: String in DirAccess.get_files_at(UNIT_DATA_DIR):
		# Exported builds list converted resources as "<name>.tres.remap".
		var resource_name: String = file_name.trim_suffix(".remap")
		var extension: String = resource_name.get_extension()
		if extension != "tres" and extension != "res":
			continue

		var data := load(UNIT_DATA_DIR.path_join(resource_name)) as UnitData
		if data == null:
			continue
		if data.unit_name.is_empty():
			push_warning("UnitTypeRegistry: %s has an empty unit_name, skipped" % resource_name)
			continue
		if _by_name.has(data.unit_name):
			push_error("UnitTypeRegistry: duplicate unit_name '%s' in %s" % [
				data.unit_name, resource_name
			])
			continue
		_by_name[data.unit_name] = data

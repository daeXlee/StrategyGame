class_name SaveService
extends RefCounted

# Pure file I/O for save games. Knows nothing about the world or units;
# callers hand it a Dictionary and get a Dictionary back.
# Files are zstd-compressed and written with store_var(full_objects = false),
# so Object instances can never be serialized or deserialized.

const SAVE_DIR: String = "user://saves"
const SAVE_EXTENSION: String = "sav"
const SAVE_FORMAT_VERSION: int = 1
const DEFAULT_SLOT: String = "slot_1"


# Writes to a temp file first, then swaps it in, so a crash mid-write
# cannot destroy an existing save.
static func write_save(slot: String, payload: Dictionary) -> Error:
	var path: String = _slot_path(slot)
	if path.is_empty():
		push_error("SaveService: invalid slot name '%s'" % slot)
		return ERR_INVALID_PARAMETER

	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		var dir_error: Error = DirAccess.make_dir_recursive_absolute(SAVE_DIR)
		if dir_error != OK:
			push_error("SaveService: cannot create %s (%s)" % [SAVE_DIR, error_string(dir_error)])
			return dir_error

	var save_data: Dictionary = payload.duplicate()
	save_data["format_version"] = SAVE_FORMAT_VERSION
	save_data["saved_at_unix"] = Time.get_unix_time_from_system()

	var temp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open_compressed(
		temp_path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD
	)
	if file == null:
		var open_error: Error = FileAccess.get_open_error()
		push_error("SaveService: cannot open %s (%s)" % [temp_path, error_string(open_error)])
		return open_error

	file.store_var(save_data, false)
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(temp_path)
		push_error("SaveService: write failed (%s)" % error_string(write_error))
		return write_error

	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(temp_path, path)


# Returns the full save Dictionary, or an empty Dictionary on any failure
# (missing, corrupt, wrong type, unsupported version). Never crashes.
static func read_save(slot: String) -> Dictionary:
	var path: String = _slot_path(slot)
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}

	var file: FileAccess = FileAccess.open_compressed(
		path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD
	)
	if file == null:
		push_error("SaveService: cannot open %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return {}

	var parsed: Variant = file.get_var(false)
	file.close()
	if not parsed is Dictionary:
		push_error("SaveService: %s is corrupt or not a save file" % path)
		return {}

	var save_data: Dictionary = parsed
	var version: int = int(save_data.get("format_version", 0))
	if version < 1 or version > SAVE_FORMAT_VERSION:
		push_error("SaveService: unsupported save version %d in %s" % [version, path])
		return {}
	return save_data


static func has_any_save() -> bool:
	return not list_slots().is_empty()


static func list_slots() -> PackedStringArray:
	var slots := PackedStringArray()
	if not DirAccess.dir_exists_absolute(SAVE_DIR):
		return slots
	for file_name: String in DirAccess.get_files_at(SAVE_DIR):
		if file_name.get_extension() == SAVE_EXTENSION:
			slots.append(file_name.get_basename())
	return slots


# Most recently modified slot, or "" if there are no saves.
static func get_most_recent_slot() -> String:
	var best_slot: String = ""
	var best_time: int = -1
	for slot: String in list_slots():
		var modified: int = FileAccess.get_modified_time(_slot_path(slot))
		if modified > best_time:
			best_time = modified
			best_slot = slot
	return best_slot


static func delete_save(slot: String) -> Error:
	var path: String = _slot_path(slot)
	if path.is_empty() or not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	return DirAccess.remove_absolute(path)


# Returns "" for names that could escape the save directory.
static func _slot_path(slot: String) -> String:
	if slot.is_empty() or not slot.is_valid_filename() or slot.contains("."):
		return ""
	return "%s/%s.%s" % [SAVE_DIR, slot, SAVE_EXTENSION]


# Small summary for the slot list. Returns {} if the slot is missing or unreadable.
# Note: this decodes the whole save, which is fine for a handful of slots.
# If saves get large or numerous, store the summary as a separate header in the file.
static func read_summary(slot: String) -> Dictionary:
	var save_data: Dictionary = read_save(slot)
	if save_data.is_empty():
		return {}
	var turn: int = 0
	var game_data: Variant = save_data.get("game")
	if game_data is Dictionary:
		turn = int(game_data.get("current_turn", 0))
	return {
		"slot": slot,
		"saved_at_unix": int(save_data.get("saved_at_unix", 0)),
		"turn": turn,
	}

class_name ArenaStore
extends LibraryStore

const DIRECTORY := "user://library/arenas"
const SCHEMA_VERSION := 1


func _init(storage_directory: String = DIRECTORY) -> void:
	super(storage_directory)


func list_arenas() -> Array[Dictionary]:
	var records: Array[Dictionary] = []
	skipped_count = 0
	last_error = ""
	if not DirAccess.dir_exists_absolute(directory):
		if FileAccess.file_exists(directory):
			last_error = "The Arena Library could not be opened."
		return records
	var folder := DirAccess.open(directory)
	if folder == null:
		last_error = "The Arena Library could not be opened."
		return records
	for filename in folder.get_files():
		if not filename.ends_with(".json"):
			continue
		var record := get_arena(filename.get_basename())
		if record.is_empty():
			skipped_count += 1
		else:
			records.append(record)
	last_error = ""
	records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.display_name.naturalnocasecmp_to(b.display_name) < 0)
	return records


func get_arena(id: String) -> Dictionary:
	last_error = ""
	var record := _read(_path(id)) if LibraryItem.valid_id(id) else {}
	var title: Variant = record.get("display_name")
	if record.get("schema_version") != SCHEMA_VERSION or record.get("type") != "arena" \
			or record.get("id") != id or not title is String or title.strip_edges().is_empty() or title.length() > 40:
		last_error = "This arena could not be opened. Its file has been kept."
		return {}
	var error := ArenaLayout.validate(record.get("payload"))
	if not error.is_empty():
		last_error = error + " Its file has been kept."
		return {}
	return record


func save_arena(title: String, payload: Dictionary, id: String = "") -> Dictionary:
	last_error = ArenaLayout.validate(payload)
	title = title.strip_edges()
	if not last_error.is_empty():
		return {}
	if title.is_empty() or title.length() > 40:
		last_error = "Give your arena a name up to 40 characters long."
		return {}
	var record: Dictionary
	if id.is_empty():
		id = Crypto.new().generate_random_bytes(16).hex_encode()
		while FileAccess.file_exists(_path(id)):
			id = Crypto.new().generate_random_bytes(16).hex_encode()
		record = {"schema_version": SCHEMA_VERSION, "type": "arena", "id": id,
			"created_at": int(Time.get_unix_time_from_system()), "source": {"kind": "player_created"}}
	else:
		record = get_arena(id)
		if record.is_empty():
			return {}
	record.display_name = title
	record.modified_at = int(Time.get_unix_time_from_system())
	record.payload = payload.duplicate(true)
	var serialized := JSON.stringify(record, "\t")
	if serialized.to_utf8_buffer().size() > MAX_RECORD_BYTES:
		last_error = "This arena is too large to save."
		return {}
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		last_error = "Your arena could not be saved. Check your storage and try again."
		return {}
	var temporary := _path(id) + "." + Crypto.new().generate_random_bytes(8).hex_encode() + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		last_error = "Your arena could not be saved. Check your storage and try again."
		return {}
	file.store_string(serialized)
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or DirAccess.rename_absolute(temporary, _path(id)) != OK:
		DirAccess.remove_absolute(temporary)
		last_error = "Your arena could not be saved. Any previous save has been kept."
		return {}
	return record

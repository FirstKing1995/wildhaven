class_name WorldObjectRegistry
extends RefCounted
## Indexa todos os WorldObjectType de data/world/ por type_id.

const DATA_DIR := "res://data/world/"

static var _types: Dictionary = {}


static func load_all() -> void:
	_types.clear()
	for file_name in DirAccess.get_files_at(DATA_DIR):
		var clean := file_name.trim_suffix(".remap")
		if not clean.ends_with(".tres"):
			continue
		var t := load(DATA_DIR + clean) as WorldObjectType
		if t == null:
			push_warning("Arquivo em data/world nao e WorldObjectType: " + clean)
			continue
		if _types.has(t.type_id):
			push_error("type_id repetido (%d) em %s" % [t.type_id, clean])
			continue
		_types[t.type_id] = t


static func get_type(type_id: int) -> WorldObjectType:
	if _types.is_empty():
		load_all()
	return _types.get(type_id)


static func all_ids() -> Array:
	if _types.is_empty():
		load_all()
	return _types.keys()

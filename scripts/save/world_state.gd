extends Node
## Autoload "WorldState": tudo o que o jogador mudou no mundo, por celula.
## Os dados base (CellData) nunca mudam; aqui fica so a diferenca (delta).
##
## Delta de uma celula:
##   removed: { id_local: true }          objetos base que sumiram
##   states:  { id_local: novo_tipo }     objetos base que mudaram de tipo (arvore -> toco)
##   placed:  { uid: {kind, pos, yaw} }   objetos colocados pelo jogador

var _cells: Dictionary = {}   # cell_index -> delta
var _dirty: Dictionary = {}   # cell_index -> true
var next_uid: int = 1


func get_delta(cell: Vector2i) -> Dictionary:
	return _cells.get(WorldGrid.cell_index(cell), {})


func has_delta(cell: Vector2i) -> bool:
	return _cells.has(WorldGrid.cell_index(cell))


func is_removed(cell: Vector2i, local_index: int) -> bool:
	return get_delta(cell).get("removed", {}).has(local_index)


func type_override(cell: Vector2i, local_index: int, base_type: int) -> int:
	return get_delta(cell).get("states", {}).get(local_index, base_type)


func remove_object(object_id: int) -> void:
	var cell := WorldGrid.cell_of_object(object_id)
	var d := _delta_for_write(cell)
	var local := WorldGrid.local_of_object(object_id)
	d["removed"][local] = true
	d["states"].erase(local)
	EventBus.world_object_removed.emit(object_id)


func set_object_type(object_id: int, new_type: int) -> void:
	var cell := WorldGrid.cell_of_object(object_id)
	var d := _delta_for_write(cell)
	d["states"][WorldGrid.local_of_object(object_id)] = new_type
	EventBus.world_object_changed.emit(object_id, new_type)


func add_placed(kind: StringName, pos: Vector3, yaw: float) -> Dictionary:
	var cell := WorldGrid.cell_of(pos)
	var uid := next_uid
	next_uid += 1
	var entry := {"uid": uid, "kind": String(kind), "pos": pos, "yaw": yaw}
	_delta_for_write(cell)["placed"][uid] = entry
	EventBus.placed_object_added.emit(cell, uid)
	return entry


func remove_placed(cell: Vector2i, uid: int) -> void:
	_delta_for_write(cell)["placed"].erase(uid)
	EventBus.placed_object_removed.emit(cell, uid)


func placed_in(cell: Vector2i) -> Array:
	return get_delta(cell).get("placed", {}).values()


func dirty_cells() -> Array:
	var out: Array = []
	for idx: int in _dirty:
		out.append(WorldGrid.cell_from_index(idx))
	return out


func clear_dirty() -> void:
	_dirty.clear()


func clear_all() -> void:
	_cells.clear()
	_dirty.clear()
	next_uid = 1


func _delta_for_write(cell: Vector2i) -> Dictionary:
	var idx := WorldGrid.cell_index(cell)
	if not _cells.has(idx):
		_cells[idx] = {"removed": {}, "states": {}, "placed": {}}
	_dirty[idx] = true
	return _cells[idx]


# --- Conversao para JSON (chaves viram texto, vetores viram listas) ---

func cell_to_json(cell: Vector2i) -> Dictionary:
	var d := get_delta(cell)
	var placed: Array = []
	for e: Dictionary in d.get("placed", {}).values():
		var p: Vector3 = e.pos
		placed.append({"uid": e.uid, "kind": e.kind, "pos": [p.x, p.y, p.z], "yaw": e.yaw})
	var states: Dictionary = {}
	for k: int in d.get("states", {}):
		states[str(k)] = d.states[k]
	return {
		"cell": [cell.x, cell.y],
		"removed": d.get("removed", {}).keys(),
		"states": states,
		"placed": placed,
	}


func cell_from_json(data: Dictionary) -> void:
	var cell := Vector2i(int(data.cell[0]), int(data.cell[1]))
	var d := {"removed": {}, "states": {}, "placed": {}}
	for r in data.get("removed", []):
		d.removed[int(r)] = true
	var states: Dictionary = data.get("states", {})
	for k: String in states:
		d.states[int(k)] = int(states[k])
	for e: Dictionary in data.get("placed", []):
		var uid := int(e.uid)
		d.placed[uid] = {"uid": uid, "kind": String(e.kind),
			"pos": Vector3(e.pos[0], e.pos[1], e.pos[2]), "yaw": float(e.yaw)}
		next_uid = maxi(next_uid, uid + 1)
	_cells[WorldGrid.cell_index(cell)] = d


func all_cells_with_delta() -> Array:
	var out: Array = []
	for idx: int in _cells:
		out.append(WorldGrid.cell_from_index(idx))
	return out

extends Node
## Autoload "SaveManager": grava e le o slot. So orquestra; cada sistema
## entrega seu proprio estado (save_state / load_state).
##
## user://saves/slot_1/
##   meta.json, player.json, world.json, cells/c_X_Y.json
## user://saves/slot_1_bak/   copia do save anterior

const SAVE_VERSION := 2
const GAME_VERSION := "0.2.1-fase2"
## Versao do mundo gerado (tools/bake_world.gd). Quando o mundo e regerado, os objetos mudam
## de indice: as mudancas salvas nas celulas deixam de valer e sao descartadas (o jogador,
## o tempo de jogo e as descobertas continuam).
const WORLD_VERSION := 3

var slot_name: String = "slot_1"
var play_seconds: float = 0.0


func _process(delta: float) -> void:
	play_seconds += delta


func slot_dir() -> String:
	return "user://saves/" + slot_name


func backup_dir() -> String:
	return "user://saves/" + slot_name + "_bak"


func has_save() -> bool:
	return FileAccess.file_exists(slot_dir().path_join("meta.json"))


## Salva o jogo. full = regrava todas as celulas com delta (e nao so as sujas).
func save_game(full: bool = false) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var dir := slot_dir()
	if has_save():
		_copy_dir(dir, backup_dir())
	var t_backup := Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(dir.path_join("cells"))

	var ok := true
	var meta := {
		"save_version": SAVE_VERSION,
		"game_version": GAME_VERSION,
		"world_version": WORLD_VERSION,
		"updated": Time.get_datetime_string_from_system(),
		"play_seconds": play_seconds,
	}
	ok = _write_json(dir.path_join("meta.json"), meta) and ok
	ok = _write_json(dir.path_join("player.json"), _player_state()) and ok
	var world := {"next_uid": WorldState.next_uid}
	for n in get_tree().get_nodes_in_group(&"persist_world"):
		world[n.persist_key()] = n.save_state()
	ok = _write_json(dir.path_join("world.json"), world) and ok

	var cells: Array = WorldState.all_cells_with_delta() if full else WorldState.dirty_cells()
	for cell: Vector2i in cells:
		ok = _write_json(dir.path_join("cells/%s.json" % WorldGrid.cell_key(cell)),
			WorldState.cell_to_json(cell)) and ok
	if ok:
		WorldState.clear_dirty()
	var info := {
		"ok": ok,
		"cells_written": cells.size(),
		"backup_ms": (t_backup - t0) / 1000.0,
		"total_ms": (Time.get_ticks_usec() - t0) / 1000.0,
	}
	EventBus.game_saved.emit(info)
	return info


## Carrega o slot. Se estiver ilegivel, tenta a copia de seguranca.
func load_game() -> Dictionary:
	var info := _load_from(slot_dir())
	if not info.ok and DirAccess.dir_exists_absolute(backup_dir()):
		push_warning("Save principal ilegivel, usando a copia de seguranca.")
		info = _load_from(backup_dir())
		info["from_backup"] = true
	EventBus.game_loaded.emit(info)
	return info


func _load_from(dir: String) -> Dictionary:
	var meta: Variant = _read_json(dir.path_join("meta.json"))
	if not meta is Dictionary:
		return {"ok": false, "reason": "meta.json ausente ou corrompido"}
	var version := int(meta.get("save_version", 0))
	if version > SAVE_VERSION:
		return {"ok": false, "reason": "save de uma versao mais nova do jogo"}
	# Versao 1 = mundo de teste das Fases 0 e 1: os objetos mudaram de lugar e de id na Fase 2.
	# Nao ha o que migrar; o jogo comeca de novo (avisado no CHANGELOG).
	if version < 2:
		return {"ok": false, "reason": "save do mundo de teste (Fases 0 e 1)"}
	var player: Variant = _read_json(dir.path_join("player.json"))
	var world: Variant = _read_json(dir.path_join("world.json"))
	if not player is Dictionary or not world is Dictionary:
		return {"ok": false, "reason": "player.json ou world.json corrompido"}
	WorldState.clear_all()
	var cells_dir := dir.path_join("cells")
	var count := 0
	var same_world := int(meta.get("world_version", 2)) == WORLD_VERSION
	if not same_world:
		push_warning("Mundo regerado desde este save: mudancas nas celulas descartadas.")
	for f in (DirAccess.get_files_at(cells_dir) if same_world else PackedStringArray()):
		if not f.ends_with(".json"):
			continue
		var c: Variant = _read_json(cells_dir.path_join(f))
		if not c is Dictionary:
			return {"ok": false, "reason": "celula corrompida: " + f}
		WorldState.cell_from_json(c)
		count += 1
	WorldState.next_uid = maxi(WorldState.next_uid, int(world.get("next_uid", 1)))
	WorldState.clear_dirty()
	play_seconds = float(meta.get("play_seconds", 0.0))
	for p in get_tree().get_nodes_in_group(&"persist_player"):
		p.load_state(player)
	for n in get_tree().get_nodes_in_group(&"persist_world"):
		n.load_state(world.get(n.persist_key(), {}))
	return {"ok": true, "cells": count, "save_version": version, "world_reset": not same_world}


func _player_state() -> Dictionary:
	for p in get_tree().get_nodes_in_group(&"persist_player"):
		return p.save_state()
	return {}


## Escrita segura: grava .tmp, confere lendo de volta, depois troca pelo definitivo.
func _write_json(path: String, data: Variant) -> bool:
	var text := JSON.stringify(data)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Nao consegui gravar " + tmp)
		return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		push_error("Conferencia falhou em " + tmp)
		return false
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path) == OK


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _copy_dir(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for f in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))
	for sub in DirAccess.get_directories_at(from):
		_copy_dir(from.path_join(sub), to.path_join(sub))

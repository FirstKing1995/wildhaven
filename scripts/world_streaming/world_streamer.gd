class_name WorldStreamer
extends Node3D
## Carrega e descarrega celulas em volta do alvo (jogador), sem travar o jogo:
## - le os dados em segundo plano (ResourceLoader em thread);
## - monta no maximo 'frame_budget_ms' por quadro;
## - usa distancias de entrada e saida diferentes (histerese).
## Ver docs/ARCHITECTURE.md secao 2.4 e a Skill godot-3d-open-world.

signal initial_load_finished

@export var target: Node3D
@export var full_enter: float = 192.0
@export var full_exit: float = 256.0
@export var visual_enter: float = 448.0
@export var visual_exit: float = 512.0
## Floresta distante (so arvores simples). 0 desliga.
@export var far_enter: float = 1500.0
@export var far_exit: float = 1650.0
@export var frame_budget_ms: float = 2.0
@export var interact_reach: float = 4.0

var cells: Dictionary = {}          # Vector2i -> CellRuntime
var _data_cache: Dictionary = {}    # Vector2i -> CellData
var _pending_load: Dictionary = {}  # Vector2i -> caminho
var _building: Dictionary = {}      # Vector2i -> CellRuntime ainda montando
var _exists_cache: Dictionary = {}  # Vector2i -> bool (os dados base nao mudam durante o jogo)
var _queue: Array = []              # [Vector2i, nivel] ordenado por prioridade
var _last_scan_cell := Vector2i(-999, -999)
var _scan_timer := 0.0
var _initial_done := false

# Estatisticas para o painel F3 e os testes.
var stats := {"builds": 0, "unloads": 0, "max_build_ms": 0.0, "last_build_ms": 0.0,
	"queue": 0, "loading": 0, "frame_work_ms": 0.0, "max_frame_work_ms": 0.0,
	"max_scan_ms": 0.0, "max_unload_ms": 0.0, "max_data_get_ms": 0.0}


func _ready() -> void:
	WorldObjectRegistry.load_all()
	for i in WorldGrid.CELLS_PER_SIDE * WorldGrid.CELLS_PER_SIDE:
		_cell_exists(WorldGrid.cell_from_index(i))
	EventBus.placed_object_added.connect(_on_placed_added)
	EventBus.placed_object_removed.connect(_on_placed_removed)


func _exit_tree() -> void:
	CellRuntime.free_shared_shapes()


func _process(delta: float) -> void:
	if target == null:
		return
	var t0 := Time.get_ticks_usec()
	_scan_timer -= delta
	var cur := WorldGrid.cell_of(target.global_position)
	if cur != _last_scan_cell or _scan_timer <= 0.0:
		_last_scan_cell = cur
		_scan_timer = 0.25
		var ts := Time.get_ticks_usec()
		_scan()
		stats.max_scan_ms = maxf(stats.max_scan_ms, (Time.get_ticks_usec() - ts) / 1000.0)
	_work(t0)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	stats.frame_work_ms = ms
	stats.max_frame_work_ms = maxf(stats.max_frame_work_ms, ms)
	stats.queue = _queue.size()
	stats.loading = _pending_load.size()
	if not _initial_done and _queue.is_empty() and _pending_load.is_empty():
		_initial_done = true
		initial_load_finished.emit()


## Carrega tudo o que esta perto de uma vez (inicio do jogo, apos teleporte).
func force_load_now() -> void:
	_scan()
	while not _queue.is_empty():
		var item: Array = _queue.pop_front()
		_apply(item[0], item[1], true)


func is_ready_at_target() -> bool:
	return _initial_done


func level_of(cell: Vector2i) -> int:
	return cells[cell].level if cells.has(cell) else CellRuntime.Level.NONE


func _scan() -> void:
	var pos := target.global_position
	var center := WorldGrid.cell_of(pos)
	var r := int(ceil(maxf(visual_exit, far_exit) / WorldGrid.CELL_SIZE)) + 1
	var wanted: Dictionary = {}
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var c := center + Vector2i(dx, dz)
			if not WorldGrid.is_inside_world(c) or not _cell_exists(c):
				continue
			var cur := level_of(c)
			var d := _distance_to_cell(pos, c)
			var want: int = CellRuntime.Level.NONE
			if d < full_enter or (cur == CellRuntime.Level.FULL and d < full_exit):
				want = CellRuntime.Level.FULL
			elif d < visual_enter or (cur >= CellRuntime.Level.VISUAL and d < visual_exit):
				want = CellRuntime.Level.VISUAL
			elif d < far_enter or (cur >= CellRuntime.Level.FAR and d < far_exit):
				want = CellRuntime.Level.FAR
			if want != cur:
				wanted[c] = want
	# Celulas carregadas fora do quadrado de busca: descarregar.
	for c: Vector2i in cells:
		if WorldGrid.cell_distance(c, center) > r:
			wanted[c] = CellRuntime.Level.NONE
	# Prioridade: descarregar primeiro, depois as mais perto e a frente do movimento.
	var forward := -target.global_basis.z
	var list: Array = []
	for c: Vector2i in wanted:
		var to_cell := WorldGrid.cell_center(c) - pos
		var prio := _distance_to_cell(pos, c) - 64.0 * forward.dot(to_cell.normalized())
		if wanted[c] == CellRuntime.Level.NONE:
			prio = -1e9
		list.append([c, wanted[c], prio])
	list.sort_custom(func(a, b): return a[2] < b[2])
	_queue.clear()
	for item in list:
		_queue.append([item[0], item[1]])
		if item[1] != CellRuntime.Level.NONE:
			_request_data(item[0])


func _work(t0: int) -> void:
	var budget_us := frame_budget_ms * 1000.0
	var i := 0
	while i < _queue.size():
		if Time.get_ticks_usec() - t0 > budget_us:
			return
		var item: Array = _queue[i]
		if _apply(item[0], item[1], false):
			_queue.remove_at(i)
		else:
			i += 1


## Aplica o nivel desejado. Devolve falso se os dados ainda estao carregando.
func _apply(c: Vector2i, want: int, blocking: bool) -> bool:
	if _building.has(c) and (want == CellRuntime.Level.NONE or _building[c].level != want):
		_building[c].release()
		_building.erase(c)
	if want == CellRuntime.Level.NONE:
		if cells.has(c):
			var tu := Time.get_ticks_usec()
			cells[c].release()
			cells.erase(c)
			stats.unloads += 1
			stats.max_unload_ms = maxf(stats.max_unload_ms, (Time.get_ticks_usec() - tu) / 1000.0)
			EventBus.cell_unloaded.emit(c)
		return true
	var tg := Time.get_ticks_usec()
	var data := _get_data(c, blocking)
	stats.max_data_get_ms = maxf(stats.max_data_get_ms, (Time.get_ticks_usec() - tg) / 1000.0)
	if data == null:
		return false
	var t := Time.get_ticks_usec()
	if not _building.has(c):
		var fresh := CellRuntime.new()
		add_child(fresh)
		fresh.setup(c, data, want)
		_building[c] = fresh
	var rt: CellRuntime = _building[c]
	var deadline := t + (60_000_000 if blocking else int(frame_budget_ms * 1000.0))
	var done := rt.build_until(deadline)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	stats.last_build_ms = ms
	stats.max_build_ms = maxf(stats.max_build_ms, ms)
	if not done:
		return false
	# A versao antiga (outro nivel) so sai quando a nova esta pronta: nada pisca.
	if cells.has(c):
		cells[c].release()
	_building.erase(c)
	cells[c] = rt
	stats.builds += 1
	EventBus.cell_loaded.emit(c, want)
	return true


func _request_data(c: Vector2i) -> void:
	if _data_cache.has(c) or _pending_load.has(c):
		return
	var path := WorldGrid.cell_file(c)
	if ResourceLoader.load_threaded_request(path, "Resource", false) == OK:
		_pending_load[c] = path


func _get_data(c: Vector2i, blocking: bool) -> CellData:
	if _data_cache.has(c):
		return _data_cache[c]
	if not _pending_load.has(c):
		_request_data(c)
	var path: String = _pending_load.get(c, WorldGrid.cell_file(c))
	var status := ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not blocking:
		return null
	if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_pending_load.erase(c)
		push_error("Falha ao carregar " + path)
		return null
	var data := ResourceLoader.load_threaded_get(path) as CellData
	_pending_load.erase(c)
	if data != null:
		_data_cache[c] = data
	return data


## Perguntar ao disco a cada varredura custava ate 5,6 ms (medido em 06/12/2026).
func _cell_exists(c: Vector2i) -> bool:
	if not _exists_cache.has(c):
		_exists_cache[c] = ResourceLoader.exists(WorldGrid.cell_file(c))
	return _exists_cache[c]


func _distance_to_cell(pos: Vector3, c: Vector2i) -> float:
	var o := WorldGrid.cell_origin(c)
	var dx := maxf(maxf(o.x - pos.x, 0.0), pos.x - (o.x + WorldGrid.CELL_SIZE))
	var dz := maxf(maxf(o.z - pos.z, 0.0), pos.z - (o.z + WorldGrid.CELL_SIZE))
	return Vector2(dx, dz).length()


# --- Interacao ---

## Devolve {kind: "object", id, type} ou {kind: "placed", cell, uid} ou {}.
func resolve_hit(hit: Dictionary) -> Dictionary:
	if hit.is_empty():
		return {}
	var collider: Object = hit.get("collider")
	if collider is Node and collider.has_meta(&"placed_uid"):
		return {"kind": "placed", "cell": collider.get_meta(&"placed_cell"), "uid": collider.get_meta(&"placed_uid")}
	if collider is CellRuntime:
		var rt: CellRuntime = collider
		var local := rt.local_from_shape(hit.get("rid", RID()), hit.get("shape", -1))
		if local >= 0:
			return {"kind": "object", "id": WorldGrid.object_id(rt.cell, local), "type": rt.current_type(local)}
	return {}


## Aplica a interacao. Devolve o item ganho {item, amount} ou {}.
func interact(target_info: Dictionary) -> Dictionary:
	match target_info.get("kind", ""):
		"placed":
			WorldState.remove_placed(target_info.cell, target_info.uid)
			return {"item": &"caixa", "amount": 1}
		"object":
			var ot := WorldObjectRegistry.get_type(target_info.type)
			if ot == null:
				return {}
			match ot.interaction:
				WorldObjectType.Interaction.CUT:
					if ot.becomes_type >= 0:
						WorldState.set_object_type(target_info.id, ot.becomes_type)
					else:
						WorldState.remove_object(target_info.id)
				WorldObjectType.Interaction.PICK_UP:
					WorldState.remove_object(target_info.id)
				_:
					return {}
			_refresh(target_info.id)
			return {"item": ot.yield_item, "amount": ot.yield_amount}
	return {}


func place_box(pos: Vector3, yaw: float) -> void:
	WorldState.add_placed(&"caixa", pos, yaw)


func _refresh(object_id: int) -> void:
	var c := WorldGrid.cell_of_object(object_id)
	if cells.has(c):
		cells[c].refresh_object(WorldGrid.local_of_object(object_id))


func _on_placed_added(c: Vector2i, uid: int) -> void:
	if not cells.has(c):
		return
	for e: Dictionary in WorldState.placed_in(c):
		if e.uid == uid:
			cells[c].spawn_placed(e)


func _on_placed_removed(c: Vector2i, uid: int) -> void:
	if cells.has(c):
		cells[c].despawn_placed(uid)


## Recarrega todas as celulas (apos carregar um save).
func reload_all() -> void:
	for c: Vector2i in cells.keys():
		cells[c].release()
	cells.clear()
	for c: Vector2i in _building.keys():
		_building[c].release()
	_building.clear()
	_initial_done = false
	force_load_now()


# --- Numeros para o painel ---

func count_levels() -> Vector3i:
	var out := Vector3i.ZERO
	for c: Vector2i in cells:
		match cells[c].level:
			CellRuntime.Level.FULL:
				out.x += 1
			CellRuntime.Level.VISUAL:
				out.y += 1
			CellRuntime.Level.FAR:
				out.z += 1
	return out


func count_live_objects() -> int:
	var n := 0
	for c: Vector2i in cells:
		n += cells[c].live_objects
	return n

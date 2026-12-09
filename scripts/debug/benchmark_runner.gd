class_name BenchmarkRunner
extends Node
## Testes automaticos da Fase 0. Gravam o resultado em res://benchmarks/ e fecham o jogo.
##   rota          parado 20 s, andando 30 s, voo a 60 m/s cruzando o mapa
##   persist       10 idas e voltas de 1,5 km conferindo as mudancas; depois salva
##   persist_check abre o save do teste anterior e confere tudo de novo
##   movimento     pista de teste do controle (velocidade, pulo, degraus, rampas, teto, passos)
##   foto          tira uma captura de tela do ponto inicial e fecha

const OUT_DIR := "res://benchmarks/"
const PROBE_CELL := Vector2i(10, 16)   # floresta perto do inicio
const FLY_SPEED := 60.0
const ROUND_TRIPS := 10

var mode: String = "rota"
var main: Node3D

var _player: Player
var _streamer: WorldStreamer
var _stats := FrameStats.new()
var _recording := false
var _mem_peak := 0.0
var _vram_peak := 0.0
var _spikes: Array = []
var _prev_stream := {}


func _ready() -> void:
	_player = main.player
	_streamer = main.streamer
	_player.autopilot = true
	_player.set_flying(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_run.call_deferred()


func _process(delta: float) -> void:
	_mem_peak = maxf(_mem_peak, Performance.get_monitor(Performance.MEMORY_STATIC))
	_vram_peak = maxf(_vram_peak, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	if _recording:
		_stats.add(delta * 1000.0)
		if delta * 1000.0 > 40.0 and _spikes.size() < 30:
			var p := _player.global_position
			_spikes.append({"ms": snappedf(delta * 1000.0, 0.1),
				"pos": [int(p.x), int(p.y), int(p.z)],
				"stream_prev_ms": _prev_stream.get("frame_work_ms", 0.0),
				"builds_delta": _streamer.stats.builds - _prev_stream.get("builds", 0),
				"unloads_delta": _streamer.stats.unloads - _prev_stream.get("unloads", 0),
				"process_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.1),
				"physics_ms": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.1)})
	_prev_stream = _streamer.stats.duplicate()


func _run() -> void:
	await _wait_streaming_idle()
	await _wait_seconds(2.0)
	var result := {
		"mode": mode,
		"date": Time.get_datetime_string_from_system(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"resolution": str(get_viewport().get_visible_rect().size),
		"terrain_dir": main.terrain.data_directory,
		"terrain_regions": main.terrain.data.get_region_count(),
	}
	match mode:
		"rota":
			result.merge(await _route())
		"persist":
			result.merge(await _persist())
		"persist_check":
			result.merge(await _persist_check())
		"descobertas":
			result.merge(await _discoveries())
		"perfil":
			result.merge(await PerfProfile.new().run(self, main))
		"movimento":
			result.merge(await MovementTest.new().run(self, _player))
		"foto":
			# Varias vistas para conferir o visual: inicio, floresta de folhosas,
			# pinheiros (oeste) e a margem do lago. [x, z, direcao em graus, inclinacao]
			var vistas := [[2560.0, 4520.0, 0.0, -2.0, "inicio"], [2350.0, 3900.0, 40.0, -3.0, "folhosas"],
				[1000.0, 3300.0, 120.0, -2.0, "pinheiros"], [2560.0, 3000.0, 0.0, -4.0, "lago"]]
			for v: Array in vistas:
				await _go_to(Vector3(v[0], 0.0, v[1]))
				_player.global_position.y = main.ground_height(_player.global_position) + 0.1
				_player.rotation.y = deg_to_rad(v[2])
				_player.head.rotation.x = deg_to_rad(v[3])
				await _settle()
				await _wait_seconds(1.5)
				_screenshot("foto_" + String(v[4]))
			_player.head.rotation.x = 0.0
			# Menu de pausa aberto, para conferir o layout.
			var pause := PauseMenu.new()
			main.add_child(pause)
			pause.open()
			await _wait_seconds(0.5)
			_screenshot("menu")
			pause.close()
	result["ram_static_peak_mb"] = snappedf(_mem_peak / 1048576.0, 0.1)
	result["vram_peak_mb"] = snappedf(_vram_peak / 1048576.0, 0.1)
	result["streamer"] = _streamer.stats.duplicate()
	result["spikes_over_40ms"] = _spikes
	result["enfeites"] = GrassField.detail_counts
	result["enfeites_malhas"] = main.get_node("Grama")._detail_meshes.keys()
	_write(result)
	get_tree().quit()


# --- Rota de desempenho ---

func _route() -> Dictionary:
	var out := {}
	# 1) Parado, girando a camera.
	_begin()
	var t := 0.0
	while t < 20.0:
		var dt := await _frame()
		t += dt
		_player.rotate_y(deg_to_rad(18.0) * dt)
		_ground(_player, 0.1)
	out["parado"] = _end()
	# Captura fora da medicao: ler a imagem da GPU trava ~100 ms e sujava o resultado.
	_screenshot("parado")
	await _settle()
	# 2) Andando/correndo a 6 m/s.
	_begin()
	t = 0.0
	var dir := -_player.global_basis.z
	while t < 30.0:
		var dt := await _frame()
		t += dt
		_player.global_position += Vector3(dir.x, 0, dir.z).normalized() * 6.0 * dt
		_ground(_player, 0.1)
	out["andando"] = _end()
	# 3) Voo a 60 m/s por todo o terreno carregado.
	var size := float(main.terrain.data.get_region_count())
	var side := sqrt(size) * WorldGrid.REGION_SIZE
	var m := 120.0
	var points := [Vector3(m, 0, m), Vector3(side - m, 0, side - m), Vector3(side - m, 0, m),
		Vector3(m, 0, side - m), Vector3(side * 0.5, 0, side * 0.5)]
	_player.global_position = Vector3(points[0].x, _player.global_position.y, points[0].z)
	_ground(_player, 30.0)
	_streamer.force_load_now()
	await _settle()
	_streamer.stats.max_frame_work_ms = 0.0
	_streamer.stats.max_build_ms = 0.0
	_begin()
	var flown := 0.0
	for i in range(1, points.size()):
		var target: Vector3 = points[i]
		while true:
			var dt := await _frame()
			var to := Vector3(target.x - _player.global_position.x, 0, target.z - _player.global_position.z)
			if to.length() < 2.0:
				break
			var step := minf(to.length(), FLY_SPEED * dt)
			_player.look_at(_player.global_position + to, Vector3.UP)
			_player.global_position += to.normalized() * step
			flown += step
			_ground(_player, 30.0)
	out["voo"] = _end()
	out["voo"]["distance_m"] = int(flown)
	out["voo"]["streamer_max_frame_work_ms"] = _streamer.stats.max_frame_work_ms
	out["voo"]["streamer_max_build_ms"] = _streamer.stats.max_build_ms
	_screenshot("fim")
	return out


func _ground(p: Node3D, above: float) -> void:
	p.global_position.y = main.ground_height(p.global_position) + above


# --- Persistencia ---

func _persist() -> Dictionary:
	# Encurta a floresta distante para a celula de teste descarregar de verdade a 1,8 km.
	_streamer.far_enter = 600.0
	_streamer.far_exit = 700.0
	var home := WorldGrid.cell_center(PROBE_CELL)
	await _go_to(home)
	var rt: CellRuntime = _streamer.cells.get(PROBE_CELL)
	if rt == null or rt.level != CellRuntime.Level.FULL:
		return {"pass": false, "reason": "celula de teste nao carregou"}
	var expected := _make_changes(rt)
	var failures: Array = []
	var far := Vector3(1900.0, 0.0, 1900.0)
	for i in ROUND_TRIPS:
		await _go_to(far)
		if _streamer.cells.has(PROBE_CELL):
			failures.append("volta %d: celula nao descarregou" % (i + 1))
		await _go_to(home)
		var errs := _verify(expected)
		for e in errs:
			failures.append("volta %d: %s" % [i + 1, e])
	var save_info := SaveManager.save_game(true)
	_write_json_file("user://persist_expected.json", expected)
	return {"pass": failures.is_empty(), "round_trips": ROUND_TRIPS, "failures": failures,
		"expected": expected, "save": save_info}


func _persist_check() -> Dictionary:
	var expected: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://persist_expected.json"))
	if not expected is Dictionary:
		return {"pass": false, "reason": "rode --bench=persist antes"}
	await _go_to(WorldGrid.cell_center(PROBE_CELL))
	var errs := _verify(expected)
	var carried := _player.carried.duplicate()
	if carried.get(&"tora", 0) != 9:
		errs.append("itens do jogador nao voltaram: " + str(carried))
	return {"pass": errs.is_empty(), "failures": errs, "player_carried": str(carried)}


## Corta 3 arvores, pega 2 pedras e 1 arbusto, coloca 2 caixas.
func _make_changes(rt: CellRuntime) -> Dictionary:
	var want := {"corte": 3, 1: 2, 2: 1}
	var changed := {}   # id -> tipo esperado (-1 = removido)
	for i in rt.data.count():
		var t := rt.current_type(i)
		var cut := WorldObjectRegistry.get_type(t).interaction == WorldObjectType.Interaction.CUT
		var key: Variant = "corte" if cut else t
		if want.get(key, 0) <= 0:
			continue
		want[key] -= 1
		var id := WorldGrid.object_id(rt.cell, i)
		var gained := _streamer.interact({"kind": "object", "id": id, "type": t})
		if gained.has("item"):
			_player.carried[gained.item] = _player.carried.get(gained.item, 0) + gained.amount
		var ot := WorldObjectRegistry.get_type(t)
		changed[str(id)] = ot.becomes_type if ot.interaction == WorldObjectType.Interaction.CUT else -1
	var placed := []
	var c := WorldGrid.cell_center(rt.cell)
	for k in 2:
		var pos := c + Vector3(5.0 + k * 3.0, 0, 5.0)
		pos.y = main.ground_height(pos)
		var e := WorldState.add_placed(&"caixa", pos, 0.0)
		placed.append(e.uid)
	return {"cell": [rt.cell.x, rt.cell.y], "changed": changed, "placed": placed,
		"base_count": rt.data.count()}


func _verify(expected: Dictionary) -> Array:
	var errs: Array = []
	var cell := Vector2i(int(expected.cell[0]), int(expected.cell[1]))
	var rt: CellRuntime = _streamer.cells.get(cell)
	if rt == null or rt.level != CellRuntime.Level.FULL:
		return ["celula nao esta carregada por completo"]
	var removed := 0
	for key: String in expected.changed:
		var id := int(key)
		var local := WorldGrid.local_of_object(id)
		var want := int(expected.changed[key])
		var got := rt.current_type(local)
		if got != want:
			errs.append("objeto %d: tipo %d, esperado %d" % [id, got, want])
		var ot := WorldObjectRegistry.get_type(want) if want >= 0 else null
		var shape_should := ot != null and ot.has_collision
		if rt.is_shape_active(local) != shape_should:
			errs.append("objeto %d: colisao errada" % id)
		if want < 0:
			removed += 1
	var live_expected := int(expected.base_count) - removed
	if rt.live_objects != live_expected:
		errs.append("objetos vivos %d, esperado %d" % [rt.live_objects, live_expected])
	for uid in expected.placed:
		if not rt.is_placed_spawned(int(uid)):
			errs.append("caixa %d sumiu" % int(uid))
	return errs


# --- Descobertas (Fase 2) ---

## Visita 4 lugares perto do inicio (o ultimo e um mirante), confere descoberta,
## revelacao e save. Com janela, fotografa cada um dos 12 lugares.
func _discoveries() -> Dictionary:
	var pm: PoiManager = main.pois
	var failures: Array = []
	var shots := DisplayServer.get_name() != "headless"
	if shots:
		for poi in pm.pois:
			await _photo_poi(poi)
	pm.load_state({})
	for id in ["acampamento", "rocha_partida", "cabana", "pedra_alta"]:
		var poi := pm.get_poi(id)
		await _go_to(Vector3(poi.x, 0, poi.z + float(poi.raio) * 0.5))
		await _wait_seconds(0.6)
		if not pm.found.has(id):
			failures.append("nao descobriu " + id)
	var revealed := pm.known.size() - pm.found.size()
	if revealed < 1:
		failures.append("mirante nao revelou nenhum lugar")
	var info := SaveManager.save_game()
	var world: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.slot_dir().path_join("world.json")))
	var saved: Array = world.get("exploracao", {}).get("descobertos", []) if world is Dictionary else []
	if saved.size() != 4:
		failures.append("save guardou %d descobertas" % saved.size())
	# Distancia a pe do inicio ate cada um dos 4 primeiros lugares.
	var start: Vector3 = main.start_position()
	var dist := {}
	for id in ["acampamento", "rocha_partida", "cabana", "pedra_alta"]:
		var poi := pm.get_poi(id)
		dist[id] = int(Vector2(poi.x, poi.z).distance_to(Vector2(start.x, start.z)))
	return {"pass": failures.is_empty(), "failures": failures, "descobertos": pm.found.keys(),
		"avistados_pelo_mirante": revealed, "distancia_do_inicio_m": dist, "save_ok": info.ok}


func _photo_poi(poi: Dictionary) -> void:
	var r: float = poi.raio
	var c := Vector3(poi.x, 0, poi.z)
	var from := c + Vector3(r * 0.9 + 14.0, 0, r * 0.9 + 14.0)
	await _go_to(from)
	_player.global_position.y = main.ground_height(_player.global_position) + 0.1
	var target := Vector3(c.x, _player.global_position.y, c.z)
	_player.look_at(target, Vector3.UP)
	_player.head.rotation.x = deg_to_rad(-4.0)
	await _settle()
	await _wait_seconds(0.5)
	_screenshot("lugar_" + String(poi.id))
	_player.head.rotation.x = 0.0


# --- Utilidades ---

func _go_to(pos: Vector3) -> void:
	_player.global_position = Vector3(pos.x, 0.0, pos.z)
	_ground(_player, 2.0)
	for k in 3:
		await get_tree().process_frame
	await _wait_streaming_idle()


func _wait_streaming_idle() -> void:
	var guard := 0
	while guard < 3000:
		await get_tree().process_frame
		guard += 1
		if _streamer.stats.queue == 0 and _streamer.stats.loading == 0 and guard > 5:
			return


## Alguns quadros sem medir depois de acoes do proprio teste (captura, teletransporte).
func _settle() -> void:
	for k in 10:
		await get_tree().process_frame


func _wait_seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _frame() -> float:
	await get_tree().process_frame
	return get_process_delta_time()


func _begin() -> void:
	_stats.clear()
	_recording = true


func _end() -> Dictionary:
	_recording = false
	var s := _stats.summary()
	s["draw_calls_last"] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	s["primitives_last"] = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	return s


func _screenshot(tag: String) -> void:
	if OS.has_feature("web"):
		return
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	img.save_png(OUT_DIR + "%s_%s_%s.png" % [mode, RenderingServer.get_current_rendering_method(), tag])


func _write(result: Dictionary) -> void:
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var path := OUT_DIR + "%s_%s_%s.json" % [stamp, mode, result.renderer]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_write_json_file(path, result)
	print("BENCH_RESULT ", JSON.stringify(result))


func _write_json_file(path: String, data: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "  "))

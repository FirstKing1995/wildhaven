extends Node3D
## Cena principal: mundo de 5 x 5 km (Fase 2), agua, pontos de interesse,
## jogador, save e testes automaticos.
##
## Argumentos (depois de "--"):
##   --terrain-dir=res://world/terrain/data_full   usa o terreno de 25 regioes
##   --bench=rota | persist | persist_check        roda um teste e fecha
##   --novo                                        ignora o save existente

const AUTOSAVE_SECONDS := 120.0

@onready var terrain: Terrain3D = $Terrain3D
@onready var streamer: WorldStreamer = $Mundo
@onready var player: Player = $Jogador

var map: Dictionary = {}
var pois: PoiManager
var _autosave := AUTOSAVE_SECONDS
var _ready_to_play := false


func _ready() -> void:
	InputSetup.ensure_actions()
	get_tree().set_auto_accept_quit(false)
	var loading := _show_loading()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--terrain-dir="):
			_replace_terrain(a.get_slice("=", 1))
	terrain.add_to_group(&"terreno")
	terrain.clipmap_target = player
	terrain.collision_target = player
	$Sol.rotation_degrees = Vector3(-34.0, 35.0, 0.0)
	var gq := GraphicsQuality.new()
	gq.name = "Qualidade"
	gq.sun = $Sol
	gq.env = $Ambiente.environment
	gq.streamer = $Mundo
	gq.terrain = terrain
	add_child(gq)
	var grass := GrassField.new()
	grass.name = "Grama"
	grass.terrain = terrain
	grass.target = player
	add_child(grass)

	player.set_physics_process(false)
	await TerrainLook.apply(terrain)
	map = MasterMap.load_json()
	var water := WaterBuilder.new()
	water.name = "Agua"
	add_child(water)
	water.build(map)
	pois = PoiManager.new()
	pois.name = "Lugares"
	pois.player = player
	add_child(pois)
	pois.build(map, ground_height)

	var bench := ""
	for a in args:
		if a.begins_with("--bench="):
			bench = a.get_slice("=", 1)
	if bench != "":
		SaveManager.slot_name = "teste"
	var fresh := args.has("--novo") or bench == "rota" or bench == "persist"
	if fresh:
		_delete_save_for_tests(bench)
	var loaded := false
	if not fresh and SaveManager.has_save():
		var info := SaveManager.load_game()
		loaded = info.ok
		if not info.ok:
			push_warning("Save nao carregado (%s): comecando um jogo novo." % info.get("reason", "?"))
	if not loaded:
		_new_game()
	_put_on_ground()
	streamer.force_load_now()
	player.set_physics_process(true)
	_ready_to_play = true
	# A cena continua sendo desenhada atras da tela de carregamento: os shaders compilam
	# aqui (pico de ~130 ms medido na R7 240) e nao no primeiro segundo de jogo.
	for k in 30:
		await get_tree().process_frame
	loading.queue_free()
	var hud := ExplorationHud.new()
	hud.name = "Exploracao"
	hud.player = player
	hud.manager = pois
	add_child(hud)
	var pause := PauseMenu.new()
	pause.name = "Pausa"
	pause.enabled = bench == ""
	add_child(pause)

	if bench == "diag":
		var d: Node = load("res://tests/tools/diag.gd").new()
		d.main = self
		add_child(d)
		d.run()
	elif bench != "":
		var runner := BenchmarkRunner.new()
		runner.name = "Benchmark"
		runner.mode = bench
		runner.main = self
		add_child(runner)


## Jogo novo: no ponto de partida do mapa-mestre, olhando para o norte (para o lago).
func _new_game() -> void:
	var start: Array = map.get("inicio", [2560.0, 4520.0])
	player.global_position = Vector3(start[0], 0.0, start[1])
	player.rotation.y = 0.0
	pois.load_state({})


func start_position() -> Vector3:
	var start: Array = map.get("inicio", [2560.0, 4520.0])
	return Vector3(start[0], 0.0, start[1])


func _show_loading() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 100
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.06)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var label := Label.new()
	label.text = "WILDHAVEN\nCarregando o mundo..."
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", 28)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_child(label)
	layer.add_child(bg)
	add_child(layer)
	return layer


## Trocar data_directory de um Terrain3D que ja carregou derruba o jogo (Terrain3D 1.1.0,
## testado em 06/12/2026). Por isso criamos um no novo ja apontando para a outra pasta.
func _replace_terrain(dir: String) -> void:
	var old := terrain
	var fresh := Terrain3D.new()
	fresh.free_editor_textures = false
	fresh.data_directory = dir
	var idx := old.get_index()
	remove_child(old)
	old.free()
	fresh.name = "Terrain3D"
	add_child(fresh)
	move_child(fresh, idx)
	terrain = fresh


func _put_on_ground() -> void:
	var h := terrain.data.get_height(player.global_position)
	if is_nan(h):
		h = 100.0
	if player.flying:
		player.global_position.y = maxf(player.global_position.y, h + 2.0)
	elif player.global_position.y < h - 0.5 or player.global_position.y > h + 50.0:
		player.global_position.y = h + 0.05


func ground_height(pos: Vector3) -> float:
	var h := terrain.data.get_height(pos)
	return 0.0 if is_nan(h) else h


func _unhandled_input(event: InputEvent) -> void:
	if not _ready_to_play:
		return
	if event.is_action_pressed(&"salvar"):
		SaveManager.save_game()
	elif event.is_action_pressed(&"carregar"):
		load_and_rebuild()


func load_and_rebuild() -> Dictionary:
	var info := SaveManager.load_game()
	if info.ok:
		_put_on_ground()
		streamer.reload_all()
	return info


func _process(delta: float) -> void:
	if not _ready_to_play or has_node("Benchmark"):
		return
	_autosave -= delta
	if _autosave <= 0.0:
		_autosave = AUTOSAVE_SECONDS
		SaveManager.save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _ready_to_play and not has_node("Benchmark"):
			SaveManager.save_game()
		get_tree().quit()


func _delete_save_for_tests(_bench: String) -> void:
	for d in [SaveManager.slot_dir(), SaveManager.backup_dir()]:
		_remove_dir(d)


func _remove_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	for sub in DirAccess.get_directories_at(path):
		_remove_dir(path.path_join(sub))
	DirAccess.remove_absolute(path)

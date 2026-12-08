class_name DebugHud
extends CanvasLayer
## Painel F3 com os numeros da Prova de Arquitetura, mira, dica e avisos.

@export var streamer: WorldStreamer
@export var player: Player

var _label: Label
var _hint: Label
var _notice: Label
var _help: Label
var _timer := 0.0
var _notice_time := 0.0
var _worst_ms := 0.0
var _worst_reset := 0.0


func _ready() -> void:
	_label = _make_label(Vector2(10, 10), 14)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 4)
	_hint = _make_label(Vector2(0, 0), 18)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hint.position.y += 40
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice = _make_label(Vector2(0, 0), 18)
	_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_notice.position.y -= 80
	_help = _make_label(Vector2(0, 0), 14)
	_help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_help.position = Vector2(10, -150)
	_help.text = "WASD andar | Shift correr | C agachar | Espaco pular | Mouse olhar\nE cortar/pegar | B colocar caixa | F voo livre (60 m/s)\nF5 salvar | F9 carregar | F3 painel | Esc pausa e opcoes"
	var cross := _make_label(Vector2.ZERO, 20)
	cross.text = "+"
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if player:
		player.hint_changed.connect(func(t: String): _hint.text = t)
	EventBus.notice.connect(_show_notice)
	EventBus.game_saved.connect(func(i: Dictionary):
		_show_notice("Jogo salvo (%d celulas, %.0f ms)" % [i.cells_written, i.total_ms] if i.ok else "Falha ao salvar"))
	EventBus.game_loaded.connect(func(i: Dictionary):
		_show_notice("Jogo carregado" if i.ok else "Nao carregou: " + str(i.get("reason", ""))))


func _make_label(pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_outline_color", Color.BLACK)
	l.add_theme_constant_override(&"outline_size", 5)
	add_child(l)
	return l


func _show_notice(text: String) -> void:
	_notice.text = text
	_notice_time = 3.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"depuracao"):
		_label.visible = not _label.visible
		_help.visible = _label.visible


func _process(delta: float) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and _hint.text == "":
		_hint.text = "Clique na tela para jogar"
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and _hint.text == "Clique na tela para jogar":
		_hint.text = ""
	_worst_ms = maxf(_worst_ms, delta * 1000.0)
	_worst_reset -= delta
	if _notice_time > 0.0:
		_notice_time -= delta
		if _notice_time <= 0.0:
			_notice.text = ""
	_timer -= delta
	if _timer > 0.0 or not _label.visible or streamer == null or player == null:
		return
	_timer = 0.25
	var p := player.global_position
	var lv := streamer.count_levels()
	var s := streamer.stats
	var lines := PackedStringArray([
		"FPS %d   pior quadro (5 s) %.1f ms" % [Engine.get_frames_per_second(), _worst_ms],
		"Renderizador: %s | %s" % [RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_name()],
		"Posicao %.0f, %.0f, %.0f   celula %s   %s" % [p.x, p.y, p.z, WorldGrid.cell_of(p), "VOO" if player.flying else "a pe"],
		"Celulas: %d completas + %d visuais + %d distantes | fila %d | lendo %d" % [lv.x, lv.y, lv.z, s.queue, s.loading],
		"Objetos vivos: %d | montagens %d (pior %.1f ms) | descargas %d" % [streamer.count_live_objects(), s.builds, s.max_build_ms, s.unloads],
		"Draw calls %d | objetos no quadro %d | triangulos %dk" % [
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000)],
		"RAM %.0f MB | VRAM %.0f MB" % [
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0],
		"Coletado: %s" % str(player.carried),
	])
	_label.text = "\n".join(lines)
	if _worst_reset <= 0.0:
		_worst_reset = 5.0
		_worst_ms = 0.0

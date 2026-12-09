class_name PauseMenu
extends CanvasLayer
## Menu de pausa (Esc) com as opcoes de conforto e controle.
## No navegador o Esc solta o mouse antes de chegar ao jogo; por isso o menu
## tambem abre quando o mouse deixa de estar preso.

var enabled: bool = true
var _root: Control
var _was_captured := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	_build()
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if enabled and event.is_action_pressed(&"pausar"):
		get_viewport().set_input_as_handled()
		if _root.visible:
			close()
		else:
			open()


func _process(_delta: float) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if enabled and _was_captured and not captured and not _root.visible:
		open()
	_was_captured = captured


func open() -> void:
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_was_captured = false


func close() -> void:
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func is_open() -> bool:
	return _root.visible


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(460, 0)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.19, 0.17, 0.97)
	style.border_color = Color(0.45, 0.55, 0.42)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	panel.add_theme_stylebox_override(&"panel", style)
	_root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_child(box)
	panel.add_child(margin)

	var title := Label.new()
	title.text = "Pausado"
	title.add_theme_font_size_override(&"font_size", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	_quality(box)
	_slider(box, "Sensibilidade do mouse", &"mouse_sensitivity", 0.2, 3.0, 0.05)
	_slider(box, "Campo de visao (graus)", &"fov", 60.0, 100.0, 1.0)
	_slider(box, "Balanco da cabeca", &"head_bob", 0.0, 1.0, 0.05)
	_slider(box, "Volume", &"volume", 0.0, 1.0, 0.05)
	_check(box, "Efeitos de camera (aterrissar, correr)", &"camera_effects")
	_check(box, "Inverter olhar vertical", &"invert_y")
	_check(box, "Mostrar bussola", &"show_compass")
	_check(box, "Agachar: apertar uma vez (em vez de segurar)", &"crouch_toggle")
	_check(box, "Correr: apertar uma vez (em vez de segurar)", &"run_toggle")

	var help := Label.new()
	help.text = "WASD andar | Shift correr | C agachar | Espaco pular\nE cortar/pegar | B caixa | F voo | F5 salvar | F9 carregar | F3 painel"
	help.add_theme_font_size_override(&"font_size", 13)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(help)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 12)
	box.add_child(row)
	_button(row, "Continuar", close)
	_button(row, "Salvar", func(): SaveManager.save_game())
	if not OS.has_feature("web"):
		_button(row, "Salvar e sair", func():
			SaveManager.save_game()
			get_tree().quit())


func _slider(parent: Control, text: String, option: StringName, lo: float, hi: float, step: float) -> void:
	var label := Label.new()
	parent.add_child(label)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = GameSettings.get(option)
	label.text = "%s: %s" % [text, _fmt(s.value)]
	s.value_changed.connect(func(v: float):
		label.text = "%s: %s" % [text, _fmt(v)]
		GameSettings.set_option(option, v))
	parent.add_child(s)


func _quality(parent: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Qualidade grafica"
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var opt := OptionButton.new()
	for n: String in GameSettings.QUALITY_NAMES:
		opt.add_item(n)
	opt.selected = GameSettings.quality
	opt.item_selected.connect(func(i: int): GameSettings.set_option(&"quality", i))
	row.add_child(opt)
	parent.add_child(row)
	# Limite de FPS: protege a placa de video de trabalhar alem do necessario.
	var row2 := HBoxContainer.new()
	var label2 := Label.new()
	label2.text = "Limite de FPS"
	label2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(label2)
	var fps := OptionButton.new()
	for v: int in GameSettings.FPS_OPTIONS:
		fps.add_item("Sem limite" if v == 0 else str(v))
	fps.selected = maxi(GameSettings.FPS_OPTIONS.find(GameSettings.max_fps), 0)
	fps.item_selected.connect(func(i: int): GameSettings.set_option(&"max_fps", GameSettings.FPS_OPTIONS[i]))
	row2.add_child(fps)
	parent.add_child(row2)


func _check(parent: Control, text: String, option: StringName) -> void:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = GameSettings.get(option)
	c.toggled.connect(func(on: bool): GameSettings.set_option(option, on))
	parent.add_child(c)


func _button(parent: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 36)
	b.pressed.connect(action)
	parent.add_child(b)


func _fmt(v: float) -> String:
	return str(int(v)) if v >= 10.0 else "%.2f" % v

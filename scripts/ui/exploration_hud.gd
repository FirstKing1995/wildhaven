class_name ExplorationHud
extends CanvasLayer
## Bussola discreta no alto da tela e aviso de "Descoberto".
## A bussola mostra so a direcao: pontos de interesse proximos ainda nao descobertos
## aparecem como sinal sem nome; descobertos ou avistados de um mirante aparecem com nome
## quando estao perto do centro. Pode ser desligada no menu de pausa.

const WIDTH := 560.0
const HEIGHT := 30.0
const FOV_DEG := 160.0          # quanto do horizonte cabe na barra
const NEAR_UNKNOWN := 300.0     # ate onde um lugar nao descoberto aparece
const NEAR_KNOWN := 1600.0
const LETTERS := ["N", "NE", "L", "SE", "S", "SO", "O", "NO"]

var player: Player
var manager: PoiManager
var _bar: Control
var _banner: Label
var _sub: Label
var _banner_time := 0.0


func _ready() -> void:
	layer = 20
	_bar = Control.new()
	_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar.custom_minimum_size = Vector2(WIDTH, HEIGHT + 22.0)
	_bar.position = Vector2(-WIDTH * 0.5, 10)
	_bar.size = Vector2(WIDTH, HEIGHT + 22.0)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_compass)
	add_child(_bar)
	_banner = _label(30, 0.30)
	_sub = _label(17, 0.30 + 0.055)
	if manager:
		manager.discovered.connect(_on_discovered)
	GameSettings.changed.connect(func(): _bar.visible = GameSettings.show_compass)
	_bar.visible = GameSettings.show_compass


func _label(font_size: int, y_frac: float) -> Label:
	var l := Label.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	l.anchor_top = y_frac
	l.anchor_bottom = y_frac
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override(&"font_size", font_size)
	l.add_theme_color_override(&"font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override(&"shadow_offset_x", 2)
	l.add_theme_constant_override(&"shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.modulate.a = 0.0
	add_child(l)
	return l


func _process(delta: float) -> void:
	if _bar.visible:
		_bar.queue_redraw()
	if _banner_time > 0.0:
		_banner_time -= delta
		var a := clampf(minf(_banner_time, 4.5 - _banner_time) * 2.0, 0.0, 1.0)
		_banner.modulate.a = a
		_sub.modulate.a = a


func _on_discovered(poi: Dictionary, revealed: int) -> void:
	_banner.text = "Descoberto: " + String(poi.nome)
	_sub.text = ""
	if revealed > 0:
		_sub.text = "Do alto, voce avista %d %s" % [revealed, "lugar novo" if revealed == 1 else "lugares novos"]
	_banner_time = 4.5


## Direcao para onde o jogador olha, em radianos: 0 = norte (-z), cresce para leste.
func heading() -> float:
	var f := -player.global_basis.z
	return atan2(f.x, -f.z)


func _draw_compass() -> void:
	if player == null:
		return
	var c := _bar
	c.draw_rect(Rect2(0, 0, WIDTH, HEIGHT), Color(0, 0, 0, 0.28))
	var head := heading()
	var font := c.get_theme_default_font()
	# Letras e tracos a cada 45 graus, tracos menores a cada 15.
	for i in 24:
		var ang := deg_to_rad(i * 15.0)
		var x := _x_of(ang, head)
		if x < 0.0:
			continue
		if i % 3 == 0:
			var txt: String = LETTERS[i / 3]
			var col := Color(1, 0.85, 0.5) if txt == "N" else Color(1, 1, 1, 0.9)
			var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			c.draw_string(font, Vector2(x - w * 0.5, HEIGHT * 0.5 + 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
		else:
			c.draw_line(Vector2(x, HEIGHT - 8), Vector2(x, HEIGHT - 2), Color(1, 1, 1, 0.45), 1.0)
	c.draw_line(Vector2(WIDTH * 0.5, 0), Vector2(WIDTH * 0.5, 4), Color(1, 1, 1, 0.8), 2.0)
	if manager == null:
		return
	var p := Vector2(player.global_position.x, player.global_position.z)
	var best_label := ""
	var best_off := 1e9
	for poi in manager.pois:
		var to := Vector2(poi.x, poi.z) - p
		var dist := to.length()
		var is_known: bool = manager.known.has(poi.id)
		if dist > (NEAR_KNOWN if is_known else NEAR_UNKNOWN) or dist < 3.0:
			continue
		var x := _x_of(atan2(to.x, -to.y), head)
		if x < 0.0:
			continue
		var y := HEIGHT * 0.5
		if manager.found.has(poi.id):
			_diamond(c, Vector2(x, y), 6.0, Color(1, 0.82, 0.3))
		elif is_known:
			_diamond(c, Vector2(x, y), 6.0, Color(1, 1, 1, 0.9))
		else:
			c.draw_circle(Vector2(x, y), 4.0, Color(1, 1, 1, 0.55))
		var off := absf(x - WIDTH * 0.5)
		if off < 40.0 and off < best_off:
			best_off = off
			best_label = ("%s  %d m" % [poi.nome, int(dist)]) if is_known else "?  %d m" % int(dist)
	if best_label != "":
		var w := font.get_string_size(best_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		c.draw_string(font, Vector2(WIDTH * 0.5 - w * 0.5, HEIGHT + 17), best_label,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.9))


func _x_of(ang: float, head: float) -> float:
	var rel := wrapf(ang - head, -PI, PI)
	var half := deg_to_rad(FOV_DEG * 0.5)
	if absf(rel) > half:
		return -1.0
	return WIDTH * 0.5 + rel / half * WIDTH * 0.5


func _diamond(c: Control, at: Vector2, s: float, col: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s), at + Vector2(s, 0), at + Vector2(0, s),
		at + Vector2(-s, 0)]), col)

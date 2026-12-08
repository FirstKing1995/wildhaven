class_name MovementTest
extends RefCounted
## Teste automatico do controle do jogador (Fase 1), rodado por --bench=movimento.
## Monta uma pista suspensa a 500 m do chao (o terreno nao interfere) com degraus,
## rampas, teto baixo e plataforma de queda, e dirige o jogador pelos campos 'script_*'.
## Cada verificacao vira uma linha {nome, ok, valor, esperado} no resultado.

const Y := 500.0

var runner: Node
var player: Player
var root: Node3D
var checks: Array = []
var _origin := Vector3.ZERO


func run(p_runner: Node, p_player: Player) -> Dictionary:
	runner = p_runner
	player = p_player
	_origin = Vector3(player.global_position.x, Y, player.global_position.z)
	_build_track()
	player.autopilot = false
	player.set_flying(false)
	player.scripted = true
	await _physics(5)

	# 1) Velocidades no plano (faixa x = 0).
	await _test_speed("andar", false, false, player.walk_speed)
	await _test_speed("correr", true, false, player.run_speed)
	await _test_speed("agachado", false, true, player.crouch_speed)

	# 2) Pulo: altura do pico.
	await _place(Vector3(0, 0, 0))
	var y0 := player.global_position.y
	var peak := y0
	player.request_jump()
	for i in 90:
		await _physics(1)
		peak = maxf(peak, player.global_position.y)
	_check("pulo_altura_m", absf((peak - y0) - player.jump_height) < 0.15, peak - y0, player.jump_height)

	# 3) Degraus: 0,3 m sobe; 0,6 m bloqueia.
	await _test_climb("degrau_30cm", Vector3(8, 0, 0), 0.3, true)
	await _test_climb("degrau_60cm", Vector3(16, 0, 0), 0.6, false)
	# Escada de 5 degraus de 0,25 m (1,25 m no total).
	await _test_climb("escada_5x25cm", Vector3(24, 0, 0), 1.25, true)

	# 4) Rampas: 30 graus sobe; 55 graus nao.
	await _test_climb("rampa_30graus", Vector3(32, 0, 0), 2.0, true)
	await _test_climb("rampa_55graus", Vector3(40, 0, 0), 2.0, false)

	# 5) Teto baixo: agachado entra, nao levanta embaixo, levanta ao sair.
	await _place(Vector3(48, 0, 0))
	player.script_crouch = true
	await _physics(10)
	player.script_move = Vector2(0, -1)
	await _physics(150)   # 2,5 s a 2 m/s = 5 m: fica embaixo do teto (z -3 a -8)
	player.script_move = Vector2.ZERO
	player.script_crouch = false
	await _physics(20)
	_check("teto_continua_agachado", player.crouched, player.crouched, true)
	player.script_crouch = true
	player.script_move = Vector2(0, -1)
	await _physics(180)
	player.script_move = Vector2.ZERO
	player.script_crouch = false
	await _physics(20)
	_check("teto_levanta_depois", not player.crouched, player.crouched, false)

	# 6) Queda de 4 m: aterrissa e emite o sinal com velocidade coerente.
	await _place(Vector3(56, 4, 0))
	var landed := [0.0]
	var cb := func(v: float): landed[0] = v
	player.landed.connect(cb)
	player.script_move = Vector2(0, -1)
	await _physics(120)
	player.script_move = Vector2.ZERO
	player.landed.disconnect(cb)
	_check("queda_aterrissou_m_s", landed[0] > 6.0, landed[0], "> 6")

	# 7) Passos: tocou som e reconheceu a superficie marcada como rocha.
	var steps: Footsteps = player.get_node("Passos")
	var before := steps.steps_played
	await _place(Vector3(0, 0, 0))
	player.script_move = Vector2(0, -1)
	await _physics(120)
	player.script_move = Vector2.ZERO
	_check("passos_tocados", steps.steps_played - before >= 4, steps.steps_played - before, ">= 4")
	_check("passos_superficie", steps.last_surface == &"rocha", String(steps.last_surface), "rocha")

	player.scripted = false
	root.queue_free()
	var passed := checks.all(func(c): return c.ok)
	return {"pass": passed, "checks": checks}


func _test_speed(name: String, run: bool, crouch: bool, expected: float) -> void:
	await _place(Vector3(0, 0, 0))
	player.script_run = run
	player.script_crouch = crouch
	player.script_move = Vector2(0, -1)
	await _physics(30)   # acelera
	var a := player.global_position
	await _physics(60)   # mede 1 s
	var d := player.global_position - a
	var speed := Vector2(d.x, d.z).length()
	player.script_move = Vector2.ZERO
	player.script_run = false
	player.script_crouch = false
	await _physics(20)
	_check(name + "_m_s", absf(speed - expected) < 0.25, speed, expected)


## Anda 3 s para frente a partir da base do obstaculo e confere a maior altura em que pisou.
func _test_climb(name: String, lane: Vector3, top: float, should_climb: bool) -> void:
	await _place(lane)
	var y0 := player.global_position.y
	var peak := y0
	player.script_move = Vector2(0, -1)
	for i in 180:   # 3 s = 12 m: o obstaculo comeca em z -3 e o topo vai ate ~z -14
		await _physics(1)
		if player.is_on_floor():
			peak = maxf(peak, player.global_position.y)
	player.script_move = Vector2.ZERO
	await _physics(10)
	var gained := peak - y0
	var climbed := gained > top - 0.1
	_check(name, climbed == should_climb, snappedf(gained, 0.01), ("sobe " if should_climb else "nao sobe ") + str(top))


func _place(local: Vector3) -> void:
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO     # olhando para -z
	player.global_position = _origin + local + Vector3(0, 0.05, 0)
	await _physics(15)


func _physics(n: int) -> void:
	for i in n:
		await runner.get_tree().physics_frame


func _check(name: String, ok: bool, value: Variant, expected: Variant) -> void:
	if value is float:
		value = snappedf(value, 0.01)
	checks.append({"nome": name, "ok": ok, "valor": value, "esperado": expected})
	print("MOV ", "OK  " if ok else "FALHOU ", name, " = ", value, " (esperado ", expected, ")")


# --- Pista ---

func _build_track() -> void:
	root = Node3D.new()
	root.name = "PistaDeTeste"
	runner.add_child(root)
	root.global_position = _origin
	# Piso unico, -x 4 a 64, z +4 a -40, marcado como rocha.
	_box(Vector3(30, -0.5, -18), Vector3(70, 1, 46), &"rocha")
	# Degrau 0,3 m (faixa x=8) e 0,6 m (x=16), comecando em z = -3.
	_box(Vector3(8, 0.15, -9), Vector3(3, 0.3, 12))
	_box(Vector3(16, 0.3, -9), Vector3(3, 0.6, 12))
	# Escada (x=24): 5 degraus de 0,25 m e 0,35 m de profundidade.
	for i in 5:
		var h := 0.25 * (i + 1)
		_box(Vector3(24, h * 0.5, -3.0 - 0.175 - 0.35 * i - (10.0 if i == 4 else 0.0) * 0.5),
			Vector3(3, h, 0.35 + (10.0 if i == 4 else 0.0)))
	# Rampas de 2 m de altura (x=32: 30 graus, x=40: 55 graus) com plato.
	_ramp(Vector3(32, 0, -3), 30.0, 2.0)
	_ramp(Vector3(40, 0, -3), 55.0, 2.0)
	# Teto baixo (x=48): vao livre de 1,4 m, de z -3 a -8, com paredes laterais.
	_box(Vector3(48, 1.4 + 0.25, -5.5), Vector3(3, 0.5, 5))
	_box(Vector3(46.2, 0.7, -5.5), Vector3(0.4, 1.4, 5))
	_box(Vector3(49.8, 0.7, -5.5), Vector3(0.4, 1.4, 5))
	# Plataforma de 4 m (x=56) terminando em z = -2.
	_box(Vector3(56, 2.0, 1), Vector3(3, 4, 6))


func _box(center: Vector3, size: Vector3, surface: StringName = &"") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	body.add_child(mi)
	if surface != &"":
		body.set_meta(&"superficie", surface)
	root.add_child(body)
	body.position = center
	return body


## Rampa que comeca no chao em 'start' e sobe para -z ate 'height', seguida de um plato.
func _ramp(start: Vector3, degrees: float, height: float) -> void:
	var run_len := height / tan(deg_to_rad(degrees))
	var slope_len := sqrt(run_len * run_len + height * height)
	var thick := 0.4
	var body := _box(Vector3.ZERO, Vector3(3, thick, slope_len))
	var mid := start + Vector3(0, height * 0.5, -run_len * 0.5)
	# Desce a placa meia espessura ao longo da normal para a face de cima ficar no plano da rampa.
	var b := Basis(Vector3.RIGHT, deg_to_rad(degrees))
	body.basis = b
	body.position = mid - b.y * thick * 0.5
	_box(start + Vector3(0, height * 0.5, -run_len - 4.0), Vector3(3, height, 8))

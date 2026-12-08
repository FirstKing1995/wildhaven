class_name Player
extends CharacterBody3D
## Jogador em primeira pessoa (Fase 1). Este script cuida so do corpo:
## andar, correr, agachar, pular, subir degraus, escorregar em encosta ingreme e voo de depuracao.
## Camera: player_camera.gd. Mira e coleta: player_interaction.gd. Passos: footsteps.gd.
## A origem do corpo fica nos pes.

signal hint_changed(text: String)
signal landed(fall_speed: float)
signal stepped_up(height: float)
signal crouch_changed(crouched: bool)

@export var streamer: WorldStreamer
@export_group("Velocidades (m/s)")
@export var walk_speed: float = 4.0
@export var run_speed: float = 7.0
@export var crouch_speed: float = 2.0
@export var fly_speed: float = 60.0
@export_group("Aceleracao (m/s2)")
@export var ground_accel: float = 45.0
@export var ground_decel: float = 55.0
@export var air_accel: float = 8.0
@export_group("Pulo")
@export var jump_height: float = 1.1
## Tempo depois de sair da borda em que ainda da para pular.
@export var coyote_time: float = 0.12
## Tempo em que um aperto de pulo antes de tocar o chao ainda vale.
@export var jump_buffer: float = 0.12
@export var fall_gravity_mult: float = 1.35
@export_group("Corpo")
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.15
@export var stand_eye: float = 1.62
@export var crouch_eye: float = 0.98
@export var step_height: float = 0.42

var flying: bool = false
var crouched: bool = false
var running: bool = false
## Contagem simples do que foi coletado (substituida pelo inventario na Fase 4).
var carried: Dictionary = {}

## Testes automaticos: com 'scripted' ligado o corpo le estes campos em vez do teclado.
var autopilot: bool = false
var scripted: bool = false
var script_move: Vector2 = Vector2.ZERO
var script_run: bool = false
var script_crouch: bool = false

@onready var head: Node3D = $Cabeca
@onready var camera: Camera3D = $Cabeca/Camera3D
@onready var shape_node: CollisionShape3D = $Colisao
@onready var interaction: PlayerInteraction = $Interacao

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _coyote := 0.0
var _jump_buffer := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
var _crouch_toggled := false
var _run_toggled := false
var _eye := 1.62


func _ready() -> void:
	add_to_group(&"persist_player")
	_eye = stand_eye
	_set_shape_height(stand_height)
	head.position.y = stand_eye
	if interaction:
		interaction.player = self
	# No navegador o mouse so pode ser preso depois de um clique do jogador.
	if not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := 0.0025 * GameSettings.mouse_sensitivity
		var dy: float = event.relative.y * (-1.0 if GameSettings.invert_y else 1.0)
		rotate_y(-event.relative.x * sens)
		head.rotate_x(-dy * sens)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))
	elif event is InputEventMouseButton and event.pressed and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"voo_livre"):
		set_flying(not flying)
	elif event.is_action_pressed(&"agachar") and GameSettings.crouch_toggle:
		_crouch_toggled = not _crouch_toggled
	elif event.is_action_pressed(&"correr") and GameSettings.run_toggle:
		_run_toggled = not _run_toggled


func set_flying(on: bool) -> void:
	flying = on
	shape_node.disabled = on
	velocity = Vector3.ZERO
	if on and crouched:
		_force_stand()


## Pede um pulo (teclado ou teste). Vale por 'jump_buffer' segundos.
func request_jump() -> void:
	_jump_buffer = jump_buffer


func _physics_process(delta: float) -> void:
	if autopilot:
		return
	if flying:
		_fly(delta)
		return
	var move := script_move if scripted else Input.get_vector(
		&"mover_esquerda", &"mover_direita", &"mover_frente", &"mover_tras")
	if not scripted and Input.is_action_just_pressed(&"pular"):
		request_jump()
	_update_crouch()
	running = _wants_run() and not crouched and move.y < -0.1

	# Velocidade horizontal com aceleracao (nada de parar ou arrancar seco).
	var speed := crouch_speed if crouched else (run_speed if running else walk_speed)
	var wish := (global_basis * Vector3(move.x, 0.0, move.y))
	wish.y = 0.0
	wish = wish.normalized() * speed * minf(move.length(), 1.0)
	var on_floor := is_on_floor()
	var accel := (ground_accel if wish.length() > 0.01 else ground_decel) if on_floor else air_accel
	var horiz := Vector3(velocity.x, 0.0, velocity.z).move_toward(wish, accel * delta)
	velocity.x = horiz.x
	velocity.z = horiz.z

	# Gravidade, pulo com tempo de tolerancia.
	_coyote = coyote_time if on_floor else maxf(_coyote - delta, 0.0)
	_jump_buffer = maxf(_jump_buffer - delta, 0.0)
	if _jump_buffer > 0.0 and _coyote > 0.0 and not crouched:
		velocity.y = sqrt(2.0 * _gravity * jump_height)
		_jump_buffer = 0.0
		_coyote = 0.0
	elif not on_floor:
		var g := _gravity * (fall_gravity_mult if velocity.y < 0.0 else 1.0)
		velocity.y -= g * delta
	if not on_floor:
		_fall_speed = maxf(_fall_speed, -velocity.y)

	var stepped := false
	if on_floor and horiz.length() > 0.1:
		stepped = _try_step_up(horiz * delta)
	if not stepped:
		move_and_slide()

	var now_floor := is_on_floor()
	if now_floor and not _was_on_floor:
		landed.emit(_fall_speed)
		_fall_speed = 0.0
	_was_on_floor = now_floor

	# Altura dos olhos acompanha o agachar suavemente.
	_eye = lerpf(_eye, crouch_eye if crouched else stand_eye, 1.0 - exp(-12.0 * delta))
	head.position.y = _eye


func _fly(delta: float) -> void:
	var input := Input.get_vector(&"mover_esquerda", &"mover_direita", &"mover_frente", &"mover_tras")
	var dir := (camera.global_basis * Vector3(input.x, 0.0, input.y)).normalized()
	var speed := fly_speed * (2.5 if Input.is_action_pressed(&"correr") else 1.0)
	velocity = dir * speed
	if Input.is_action_pressed(&"pular"):
		velocity.y += speed * 0.5
	global_position += velocity * delta


func _wants_run() -> bool:
	if scripted:
		return script_run
	return _run_toggled if GameSettings.run_toggle else Input.is_action_pressed(&"correr")


func _wants_crouch() -> bool:
	if scripted:
		return script_crouch
	return _crouch_toggled if GameSettings.crouch_toggle else Input.is_action_pressed(&"agachar")


func _update_crouch() -> void:
	var want := _wants_crouch()
	if want and not crouched:
		crouched = true
		_set_shape_height(crouch_height)
		crouch_changed.emit(true)
	elif not want and crouched and _can_stand():
		crouched = false
		_set_shape_height(stand_height)
		crouch_changed.emit(false)


func _force_stand() -> void:
	crouched = false
	_crouch_toggled = false
	_set_shape_height(stand_height)
	crouch_changed.emit(false)


## So levanta se a cabeca nao for bater em nada.
func _can_stand() -> bool:
	return not test_move(global_transform, Vector3.UP * (stand_height - crouch_height))


func _set_shape_height(h: float) -> void:
	var cap := shape_node.shape as CapsuleShape3D
	cap.height = h
	shape_node.position.y = h * 0.5


## Sobe degraus de ate 'step_height': levanta, avanca, desce de volta ao chao.
## So aceita se o chao de destino nao for ingreme (senao daria para "escalar" encostas).
func _try_step_up(motion: Vector3) -> bool:
	var xf := global_transform
	if not test_move(xf, motion):
		return false
	var lift := Vector3.UP * step_height
	if test_move(xf, lift):
		return false
	# Avanca pelo menos meio raio: a borda arredondada da capsula precisa passar do degrau.
	var probe := motion.normalized() * maxf(motion.length(), 0.18)
	var raised := xf.translated(lift)
	if test_move(raised, probe):
		return false
	var ahead := raised.translated(probe)
	var col := KinematicCollision3D.new()
	if not test_move(ahead, -lift, col):
		return false
	var rise := step_height - col.get_travel().length()
	if rise < 0.02:
		return false
	var floor_hit := _floor_ray(ahead.origin + col.get_travel() + Vector3.UP * 0.1)
	if floor_hit.is_empty() or floor_hit.normal.angle_to(Vector3.UP) > floor_max_angle:
		return false
	# Move so a parte do avanco que este quadro teria andado.
	var target := xf.origin + motion + Vector3.UP * rise
	global_position = target
	velocity.y = 0.0
	apply_floor_snap()
	stepped_up.emit(rise)
	return true


func _floor_ray(from: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.6, collision_mask, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


# --- Atalhos usados pelo resto do jogo ---

func look_hit(max_dist: float = -1.0) -> Dictionary:
	return interaction.look_hit(max_dist) if interaction else {}


func try_interact() -> Dictionary:
	return interaction.try_interact() if interaction else {}


func save_state() -> Dictionary:
	var p := global_position
	return {
		"pos": [p.x, p.y, p.z],
		"yaw": rotation.y,
		"pitch": head.rotation.x,
		"flying": flying,
		"carried": carried.duplicate(),
		"feet_origin": true,
	}


func load_state(data: Dictionary) -> void:
	var p: Array = data.get("pos", [global_position.x, global_position.y, global_position.z])
	global_position = Vector3(p[0], p[1], p[2])
	# Saves da Fase 0 guardavam o centro da capsula; agora a origem e o pe.
	if not data.get("feet_origin", false):
		global_position.y -= 0.9
	rotation.y = float(data.get("yaw", 0.0))
	head.rotation.x = float(data.get("pitch", 0.0))
	set_flying(bool(data.get("flying", false)))
	carried = {}
	var c: Dictionary = data.get("carried", {})
	for k in c:
		carried[StringName(k)] = int(c[k])
	velocity = Vector3.ZERO

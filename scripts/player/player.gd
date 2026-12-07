class_name Player
extends CharacterBody3D
## Jogador provisorio da Fase 0: anda, corre, pula, voa (depuracao),
## corta arvores, pega pedras e arbustos, coloca caixas. Sem inventario de verdade ainda.

signal hint_changed(text: String)

@export var streamer: WorldStreamer
@export var walk_speed: float = 4.5
@export var run_speed: float = 8.0
@export var fly_speed: float = 60.0
@export var jump_velocity: float = 5.0
@export var mouse_sensitivity: float = 0.0025
@export var reach: float = 4.0

var flying: bool = false
## Contagem simples do que foi coletado (substituida pelo inventario na Fase 4).
var carried: Dictionary = {}

@onready var head: Node3D = $Cabeca
@onready var camera: Camera3D = $Cabeca/Camera3D

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var _last_hint := ""
var autopilot: bool = false   # usado pelos testes automaticos


func _ready() -> void:
	add_to_group(&"persist_player")
	# No navegador o mouse so pode ser preso depois de um clique do jogador.
	if not OS.has_feature("web"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		head.rotate_x(-event.relative.y * mouse_sensitivity)
		head.rotation.x = clampf(head.rotation.x, deg_to_rad(-89), deg_to_rad(89))
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed(&"liberar_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event.is_action_pressed(&"voo_livre"):
		set_flying(not flying)
	elif event.is_action_pressed(&"interagir"):
		try_interact()
	elif event.is_action_pressed(&"colocar_caixa"):
		try_place_box()


func set_flying(on: bool) -> void:
	flying = on
	$Colisao.disabled = on
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	if autopilot:
		return
	var input := Input.get_vector(&"mover_esquerda", &"mover_direita", &"mover_frente", &"mover_tras")
	if flying:
		var dir := (camera.global_basis * Vector3(input.x, 0.0, input.y)).normalized()
		var speed := fly_speed * (2.5 if Input.is_action_pressed(&"correr") else 1.0)
		velocity = dir * speed
		if Input.is_action_pressed(&"pular"):
			velocity.y += speed * 0.5
		global_position += velocity * delta
	else:
		var dir := (global_basis * Vector3(input.x, 0.0, input.y)).normalized()
		var speed := run_speed if Input.is_action_pressed(&"correr") else walk_speed
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed
		if is_on_floor():
			if Input.is_action_just_pressed(&"pular"):
				velocity.y = jump_velocity
		else:
			velocity.y -= _gravity * delta
		move_and_slide()
	_update_hint()


func look_hit(max_dist: float = -1.0) -> Dictionary:
	var dist := max_dist if max_dist > 0.0 else (reach * 2.0 if flying else reach)
	var from := camera.global_position
	var to := from - camera.global_basis.z * dist
	var q := PhysicsRayQueryParameters3D.create(from, to,
		CellRuntime.LAYER_WORLD | CellRuntime.LAYER_INTERACT | CellRuntime.LAYER_BUILD, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(q)


func try_interact() -> Dictionary:
	if streamer == null:
		return {}
	var info := streamer.resolve_hit(look_hit())
	var gained := streamer.interact(info)
	if not gained.is_empty():
		carried[gained.item] = carried.get(gained.item, 0) + gained.amount
		EventBus.notice.emit("+%d %s" % [gained.amount, gained.item])
	return gained


func try_place_box() -> void:
	var hit := look_hit(reach * 1.5)
	if hit.is_empty() or streamer == null:
		return
	streamer.place_box(hit.position, rotation.y)


func _update_hint() -> void:
	var text := ""
	if streamer:
		var info := streamer.resolve_hit(look_hit())
		if info.get("kind") == "placed":
			text = "[E] Pegar caixa"
		elif info.get("kind") == "object":
			var ot := WorldObjectRegistry.get_type(info.type)
			if ot and ot.interaction == WorldObjectType.Interaction.CUT:
				text = "[E] Cortar " + ot.display_name
			elif ot and ot.interaction == WorldObjectType.Interaction.PICK_UP:
				text = "[E] Pegar " + ot.display_name
	if text != _last_hint:
		_last_hint = text
		hint_changed.emit(text)


func save_state() -> Dictionary:
	var p := global_position
	return {
		"pos": [p.x, p.y, p.z],
		"yaw": rotation.y,
		"pitch": head.rotation.x,
		"flying": flying,
		"carried": carried.duplicate(),
	}


func load_state(data: Dictionary) -> void:
	var p: Array = data.get("pos", [global_position.x, global_position.y, global_position.z])
	global_position = Vector3(p[0], p[1], p[2])
	rotation.y = float(data.get("yaw", 0.0))
	head.rotation.x = float(data.get("pitch", 0.0))
	set_flying(bool(data.get("flying", false)))
	carried = {}
	var c: Dictionary = data.get("carried", {})
	for k in c:
		carried[StringName(k)] = int(c[k])
	velocity = Vector3.ZERO

class_name PlayerCamera
extends Camera3D
## Efeitos de camera em primeira pessoa, todos ajustaveis em GameSettings:
## - balanco da cabeca ao andar (head_bob, 0 desliga);
## - suavizacao ao subir degrau (sempre ligada: evita o "pulo" da imagem);
## - mergulho curto ao aterrissar e visao um pouco mais aberta ao correr (camera_effects).
## Mexe so na posicao local da camera; a rotacao fica com o jogador.

@export var bob_amount: float = 0.045
@export var bob_frequency: float = 1.7   # passos por metro x 2 pi (ajustado ao passo)
@export var run_fov_add: float = 6.0

var player: Player
var _bob_phase := 0.0
var _bob_weight := 0.0
var _step_offset := 0.0
var _land_offset := 0.0
var _land_vel := 0.0


func _ready() -> void:
	player = owner as Player
	if player:
		player.stepped_up.connect(_on_stepped_up)
		player.landed.connect(_on_landed)
	fov = GameSettings.fov
	GameSettings.changed.connect(func(): fov = GameSettings.fov)


func _process(delta: float) -> void:
	if player == null:
		return
	var horiz := Vector2(player.velocity.x, player.velocity.z).length()
	var moving := player.is_on_floor() and not player.flying and horiz > 0.5
	_bob_weight = move_toward(_bob_weight, 1.0 if moving else 0.0, delta * 4.0)
	if moving:
		_bob_phase += horiz * delta * bob_frequency
	var bob := bob_amount * GameSettings.head_bob * _bob_weight
	var y := sin(_bob_phase * 2.0) * bob
	var x := cos(_bob_phase) * bob * 0.6

	# Degrau: a camera comeca abaixo e alcanca o corpo em ~0,1 s.
	_step_offset = lerpf(_step_offset, 0.0, 1.0 - exp(-18.0 * delta))

	# Aterrissagem: mola amortecida.
	if GameSettings.camera_effects:
		_land_vel += (-_land_offset * 120.0 - _land_vel * 14.0) * delta
		_land_offset += _land_vel * delta
	else:
		_land_offset = 0.0
		_land_vel = 0.0

	position = Vector3(x, y + _step_offset + _land_offset, 0.0)

	var target_fov := GameSettings.fov
	if GameSettings.camera_effects and player.running and horiz > player.walk_speed + 0.5:
		target_fov += run_fov_add
	fov = lerpf(fov, target_fov, 1.0 - exp(-6.0 * delta))


func _on_stepped_up(h: float) -> void:
	_step_offset -= h


func _on_landed(fall_speed: float) -> void:
	if fall_speed > 2.0 and GameSettings.camera_effects:
		_land_vel -= minf(fall_speed * 0.35, 3.0)

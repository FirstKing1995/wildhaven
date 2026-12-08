class_name Footsteps
extends Node
## Passos com som por superficie. Os sons sao PROVISORIOS e gerados por codigo
## (ruido filtrado com envelope), sem arquivo de terceiros. Trocar por gravacoes CC0
## (Freesound) na Fase 13; a deteccao de superficie continua a mesma.
##
## Superficie: objetos com meta "superficie" (ex.: caixa = "madeira"); no terreno,
## a textura sob o pe (Terrain3D): 0 = grama, 1 = rocha.

const MIX_RATE := 22050
const VARIATIONS := 4

## metros por passo
@export var stride_walk: float = 0.75
@export var stride_run: float = 1.05
@export var stride_crouch: float = 0.55

var player: Player
var last_surface: StringName = &""
var steps_played: int = 0

var _sounds: Dictionary = {}   # superficie -> Array[AudioStreamWAV]
var _audio: AudioStreamPlayer
var _distance := 0.0
var _terrain: Terrain3D


func _ready() -> void:
	player = owner as Player
	_audio = AudioStreamPlayer.new()
	_audio.max_polyphony = 3
	add_child(_audio)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	_sounds[&"grama"] = _make_set(rng, 0.10, 0.18, 0.0, 0.0)
	_sounds[&"rocha"] = _make_set(rng, 0.07, 0.55, 0.0, 0.0)
	_sounds[&"madeira"] = _make_set(rng, 0.11, 0.25, 140.0, 0.5)
	if player:
		player.landed.connect(_on_landed)


func _physics_process(delta: float) -> void:
	if player == null or player.flying or player.autopilot or not player.is_on_floor():
		return
	var horiz := Vector2(player.velocity.x, player.velocity.z).length()
	if horiz < 0.4:
		_distance = 0.0
		return
	_distance += horiz * delta
	var stride := stride_crouch if player.crouched else (stride_run if player.running else stride_walk)
	if _distance >= stride:
		_distance -= stride
		var vol := -14.0 if player.crouched else (-4.0 if player.running else -8.0)
		play_step(vol)


func play_step(volume_db: float) -> void:
	last_surface = current_surface()
	var options: Array = _sounds.get(last_surface, _sounds[&"grama"])
	_audio.stream = options[randi() % options.size()]
	_audio.pitch_scale = randf_range(0.9, 1.1)
	_audio.volume_db = volume_db
	_audio.play()
	steps_played += 1


func current_surface() -> StringName:
	for i in player.get_slide_collision_count():
		var col := player.get_slide_collision(i)
		if col.get_normal().y < 0.6:
			continue
		var obj := col.get_collider()
		if obj is Node and obj.has_meta(&"superficie"):
			return obj.get_meta(&"superficie")
		if obj is Node and not obj is Terrain3D:
			return &"madeira" if obj.has_meta(&"placed_uid") else &"rocha"
	if _terrain == null:
		_terrain = get_tree().get_first_node_in_group(&"terreno") as Terrain3D
	if _terrain:
		var t: Vector3 = _terrain.data.get_texture_id(player.global_position)
		var id := int(t.y) if t.z >= 0.5 else int(t.x)
		return &"rocha" if id == 1 else &"grama"
	return &"grama"


func _on_landed(fall_speed: float) -> void:
	if fall_speed > 3.0 and not player.autopilot:
		play_step(clampf(-10.0 + fall_speed, -10.0, 0.0))


## Gera VARIATIONS sons curtos: ruido com ataque rapido e queda, filtrado.
## brightness 0..1 = quanto agudo passa; tone_hz > 0 soma uma ressonancia (madeira).
func _make_set(rng: RandomNumberGenerator, length_s: float, brightness: float,
		tone_hz: float, tone_mix: float) -> Array:
	var out: Array = []
	for v in VARIATIONS:
		var n := int(MIX_RATE * length_s * rng.randf_range(0.85, 1.15))
		var data := PackedByteArray()
		data.resize(n * 2)
		var lp := 0.0
		var a := clampf(brightness, 0.02, 0.95)
		for i in n:
			var t := float(i) / MIX_RATE
			var env := minf(t / 0.004, 1.0) * exp(-t * (9.0 / length_s))
			lp += a * (rng.randf_range(-1.0, 1.0) - lp)
			var s := lp
			if tone_hz > 0.0:
				s = lerpf(s, sin(TAU * tone_hz * t), tone_mix)
			var sample := int(clampf(s * env * 0.9, -1.0, 1.0) * 32767.0)
			data.encode_s16(i * 2, sample)
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = MIX_RATE
		wav.stereo = false
		wav.data = data
		out.append(wav)
	return out

extends Node
## Autoload "GameSettings": opcoes do jogador (conforto, controles, som).
## Ficam em user://settings.cfg, separadas do save do mundo.

signal changed

const PATH := "user://settings.cfg"

var mouse_sensitivity: float = 1.0      # multiplicador (0,2 a 3)
var invert_y: bool = false
var fov: float = 75.0
## Balanco da cabeca ao andar (0 = desligado, 1 = normal).
var head_bob: float = 1.0
## Mergulho ao aterrissar e abertura da visao ao correr.
var camera_effects: bool = true
var crouch_toggle: bool = false          # falso = segurar
var run_toggle: bool = false             # falso = segurar
var volume: float = 0.8
var show_compass: bool = true


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		_apply_volume()
		return
	mouse_sensitivity = clampf(cfg.get_value("controle", "sensibilidade", mouse_sensitivity), 0.2, 3.0)
	invert_y = cfg.get_value("controle", "inverter_y", invert_y)
	crouch_toggle = cfg.get_value("controle", "agachar_alterna", crouch_toggle)
	run_toggle = cfg.get_value("controle", "correr_alterna", run_toggle)
	fov = clampf(cfg.get_value("camera", "fov", fov), 60.0, 100.0)
	head_bob = clampf(cfg.get_value("camera", "balanco", head_bob), 0.0, 1.0)
	camera_effects = cfg.get_value("camera", "efeitos", camera_effects)
	volume = clampf(cfg.get_value("som", "volume", volume), 0.0, 1.0)
	show_compass = cfg.get_value("tela", "bussola", show_compass)
	_apply_volume()
	changed.emit()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("controle", "sensibilidade", mouse_sensitivity)
	cfg.set_value("controle", "inverter_y", invert_y)
	cfg.set_value("controle", "agachar_alterna", crouch_toggle)
	cfg.set_value("controle", "correr_alterna", run_toggle)
	cfg.set_value("camera", "fov", fov)
	cfg.set_value("camera", "balanco", head_bob)
	cfg.set_value("camera", "efeitos", camera_effects)
	cfg.set_value("som", "volume", volume)
	cfg.set_value("tela", "bussola", show_compass)
	cfg.save(PATH)


## Muda uma opcao pelo nome, grava e avisa quem escuta.
func set_option(option: StringName, value: Variant) -> void:
	set(option, value)
	_apply_volume()
	save_settings()
	changed.emit()


func _apply_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.0001)))

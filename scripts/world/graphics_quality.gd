class_name GraphicsQuality
extends Node
## Aplica a qualidade grafica escolhida (GameSettings.quality) na luz, sombras e efeitos.
## A distancia de detalhe dos objetos e lida pelo CellRuntime; ao mudar, o mundo e remontado.

## Por nivel (Baixo, Medio, Alto, Ultra).
const SHADOW_DISTANCE := [60.0, 110.0, 180.0, 260.0]
const SHADOW_SPLITS := [1, 2, 4, 4]            # 1 = DirectionalLight3D.SHADOW_ORTHOGONAL
const SHADOW_ATLAS := [2048, 4096, 4096, 8192]
const SSAO := [false, false, true, true]
const GLOW := [false, true, true, true]
## Suavizacao de bordas. MSAA gerou blocos pretos na R7 240 (08/12); FXAA e leve e seguro.
const FXAA := [false, true, true, true]

var sun: DirectionalLight3D
var env: Environment
var streamer: Node
var _applied := -1


func _ready() -> void:
	GameSettings.changed.connect(apply)
	apply()


func apply() -> void:
	var q := GameSettings.quality
	if q == _applied:
		return
	var first := _applied < 0
	_applied = q
	if sun:
		sun.directional_shadow_max_distance = SHADOW_DISTANCE[q]
		match SHADOW_SPLITS[q]:
			1: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			2: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_: sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_ATLAS[q], true)
	if env:
		env.ssao_enabled = SSAO[q]
		env.glow_enabled = GLOW[q]
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if FXAA[q] else Viewport.SCREEN_SPACE_AA_DISABLED
	if not first and streamer and streamer.has_method("reload_all"):
		streamer.reload_all()

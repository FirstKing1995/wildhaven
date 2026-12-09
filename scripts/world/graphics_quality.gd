class_name GraphicsQuality
extends Node
## Aplica a qualidade grafica escolhida (GameSettings.quality) na luz, sombras e efeitos.
## A distancia de detalhe dos objetos e lida pelo CellRuntime; ao mudar, o mundo e remontado.

## Por nivel (Baixo, Medio, Alto, Ultra).
const SHADOW_DISTANCE := [40.0, 60.0, 100.0, 180.0]
## Maciez da borda da sombra (0 dura ... 5 ultra). Cada degrau custa mais amostras.
const SHADOW_FILTER := [0, 1, 2, 3]
const SHADOW_SPLITS := [1, 2, 4, 4]            # 1 = DirectionalLight3D.SHADOW_ORTHOGONAL
const SHADOW_ATLAS := [2048, 2048, 4096, 8192]
const SSAO := [false, false, true, true]
const GLOW := [false, true, true, true]
## Suavizacao de bordas. MSAA gerou blocos pretos na R7 240 (08/12); FXAA e leve e seguro.
const FXAA := [false, true, true, true]
## Escala de render: o 3D e desenhado menor e ampliado com AMD FSR 1 (ideia do "Skyrim
## Upscaler"). Interface e texto continuam nitidos. 1.0 = resolucao cheia.
const RENDER_SCALE := [0.67, 0.8, 1.0, 1.0]
## Luz rebatida entre superficies (SSIL): so no Ultra, e pesada para placas fracas.
## Filtro anisotropico (textura nitida em angulo raso): 0 desligado, 1 = 2x, 2 = 4x, 3 = 8x.
const ANISO := [0, 1, 2, 3]
## Terreno: tamanho da malha perto do jogador e se projeta sombra (perfil de 09/12:
## cada um custa ~1 ms na R7 240).
const TERRAIN_MESH := [32, 32, 48, 48]
const TERRAIN_SHADOWS := [false, false, true, true]
## Brilho com ampliacao bicubica (mais suave, ~1 ms a mais).
const GLOW_BICUBIC := [false, false, true, true]
const SSIL := [false, false, false, true]
## Neblina volumetrica: raios de sol entre as arvores. Cara: so Alto e Ultra.
const VOLUMETRIC := [false, false, true, true]
const VOLUMETRIC_SIZE := [64, 64, 64, 128]

var sun: DirectionalLight3D
var env: Environment
var terrain: Node3D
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
	RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_FILTER[q])
	if env:
		env.ssao_enabled = SSAO[q]
		env.glow_enabled = GLOW[q]
		env.ssil_enabled = SSIL[q]
		var vol: bool = VOLUMETRIC[q] and not OS.get_cmdline_user_args().has("--sem-volumetrica")
		env.volumetric_fog_enabled = vol
		if vol:
			env.volumetric_fog_density = 0.0025
			env.volumetric_fog_albedo = Color(0.9, 0.93, 1.0)
			env.volumetric_fog_anisotropy = 0.55
			env.volumetric_fog_length = 90.0
			env.volumetric_fog_detail_spread = 2.0
			env.volumetric_fog_ambient_inject = 0.5
			env.volumetric_fog_sky_affect = 0.0
			RenderingServer.environment_set_volumetric_fog_volume_size(VOLUMETRIC_SIZE[q], 48)
		if sun:
			sun.light_volumetric_fog_energy = 1.4
	RenderingServer.environment_glow_set_use_bicubic_upscale(GLOW_BICUBIC[q])
	if terrain:
		terrain.mesh_size = TERRAIN_MESH[q]
		terrain.cast_shadows = 1 if TERRAIN_SHADOWS[q] else 0
	var vp := get_viewport()
	vp.scaling_3d_scale = RENDER_SCALE[q]
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if RENDER_SCALE[q] < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.fsr_sharpness = 0.35
	vp.anisotropic_filtering_level = ANISO[q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if FXAA[q] else Viewport.SCREEN_SPACE_AA_DISABLED
	if not first and streamer and streamer.has_method("reload_all"):
		streamer.reload_all()

class_name PerfProfile
extends RefCounted
## Teste "perfil": para em vistas fixas e mede quanto cada parte custa na placa de video,
## desligando uma coisa de cada vez. Mostra onde o tempo do quadro vai.
## Uso: --bench=perfil [--qualidade=N]

const FRAMES := 90

var _runner: Node
var _main: Node3D
var _vp: Viewport


func run(runner: Node, main: Node3D) -> Dictionary:
	_runner = runner
	_main = main
	_vp = runner.get_viewport()
	RenderingServer.viewport_set_measure_render_time(_vp.get_viewport_rid(), true)
	var env: Environment = main.get_node("Ambiente").environment
	var sun: DirectionalLight3D = main.get_node("Sol")
	var grass: Node3D = main.get_node("Grama")
	var world: Node3D = main.get_node("Mundo")
	var terrain: Node3D = main.terrain
	var water: Node3D = main.get_node_or_null("Agua")
	var ssao0 := env.ssao_enabled
	var glow0 := env.glow_enabled
	var vol0 := env.volumetric_fog_enabled
	var aa0 := _vp.screen_space_aa
	var mode0 := _vp.scaling_3d_mode
	var cases := [
		["base", func(): pass, func(): pass],
		["sem_ssao", func(): env.ssao_enabled = false, func(): env.ssao_enabled = ssao0],
		["sem_glow", func(): env.glow_enabled = false, func(): env.glow_enabled = glow0],
		["sem_neblina", func(): env.fog_enabled = false; env.volumetric_fog_enabled = false, func(): env.fog_enabled = true; env.volumetric_fog_enabled = vol0],
		["sem_sombra", func(): sun.shadow_enabled = false, func(): sun.shadow_enabled = true],
		["sem_grama", func(): grass.visible = false, func(): grass.visible = true],
		["sem_objetos", func(): world.visible = false, func(): world.visible = true],
		["sem_terreno", func(): terrain.visible = false, func(): terrain.visible = true],
		["sem_agua", func(): if water: water.visible = false, func(): if water: water.visible = true],
		["terreno_sem_sombra", func(): main.terrain.cast_shadows = 0, func(): main.terrain.cast_shadows = 1],
		["terreno_malha_32", func(): main.terrain.mesh_size = 32, func(): main.terrain.mesh_size = 48],
		["escala_50", func(): _vp.scaling_3d_scale = 0.5, func(): _vp.scaling_3d_scale = 1.0],
		["so_ceu", func(): grass.visible = false; world.visible = false; terrain.visible = false,
			func(): grass.visible = true; world.visible = true; terrain.visible = true],
		["vazio_cor_lisa", func(): grass.visible = false; world.visible = false; terrain.visible = false; env.background_mode = Environment.BG_COLOR,
			func(): grass.visible = true; world.visible = true; terrain.visible = true; env.background_mode = Environment.BG_SKY],
		["vazio_sem_pos", func(): grass.visible = false; world.visible = false; terrain.visible = false; env.glow_enabled = false; env.fog_enabled = false; env.volumetric_fog_enabled = false; env.adjustment_enabled = false; _vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED; _vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; _vp.scaling_3d_scale = 1.0,
			func(): grass.visible = true; world.visible = true; terrain.visible = true; env.glow_enabled = glow0; env.fog_enabled = true; env.volumetric_fog_enabled = vol0; env.adjustment_enabled = true; _vp.screen_space_aa = aa0; _vp.scaling_3d_mode = mode0],
		["glow_sem_bicubico", func(): RenderingServer.environment_glow_set_use_bicubic_upscale(false), func(): RenderingServer.environment_glow_set_use_bicubic_upscale(true)],
	]
	var scale0 := _vp.scaling_3d_scale
	var views := [[2560.0, 4520.0, 0.0, "campo"], [2350.0, 3900.0, 40.0, "floresta"]]
	var out := {}
	for v: Array in views:
		await runner._go_to(Vector3(v[0], 0.0, v[1]))
		runner._player.global_position.y = main.ground_height(runner._player.global_position) + 0.1
		runner._player.rotation.y = deg_to_rad(v[2])
		runner._player.head.rotation.x = deg_to_rad(-3.0)
		await runner._settle()
		await runner._wait_seconds(1.5)
		var res := {}
		for c: Array in cases:
			c[1].call()
			await runner._wait_seconds(0.4)
			res[c[0]] = await _measure()
			c[2].call()
			_vp.scaling_3d_scale = scale0
			await runner._wait_seconds(0.3)
		out[v[3]] = res
	return {"perfil": out}


func _measure() -> Dictionary:
	var gpu := 0.0
	var cpu := 0.0
	var wall := 0.0
	var rid := _vp.get_viewport_rid()
	for i in FRAMES:
		await _runner.get_tree().process_frame
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(rid)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(rid)
		wall += _runner.get_process_delta_time() * 1000.0
	return {"gpu_ms": snappedf(gpu / FRAMES, 0.01), "cpu_render_ms": snappedf(cpu / FRAMES, 0.01),
		"quadro_ms": snappedf(wall / FRAMES, 0.01),
		"tris_k": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))}

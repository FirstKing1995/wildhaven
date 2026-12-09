extends Node
## Diagnostico temporario: media de TIME_PROCESS com partes desligadas.
var main: Node
func run() -> void:
	var p: Player = main.player
	p.autopilot = true
	p.set_flying(true)
	await get_tree().create_timer(3.0).timeout
	print("DIAG base ", await _avg())
	main.get_node("Exploracao").set_process(false)
	main.get_node("Exploracao").visible = false
	print("DIAG sem_hud ", await _avg())
	main.get_node("Painel").set_process(false)
	main.get_node("Painel").visible = false
	print("DIAG sem_painel ", await _avg())
	main.pois.set_physics_process(false)
	print("DIAG sem_pois ", await _avg())
	main.streamer.set_process(false)
	print("DIAG sem_streamer ", await _avg())
	main.terrain.collision_mode = 0
	print("DIAG sem_colisao_terreno ", await _avg())
	main.get_node("Agua").visible = false
	print("DIAG sem_agua ", await _avg())
	get_tree().quit()
func _avg() -> String:
	var t := 0.0
	var f := 0.0
	for i in 120:
		await get_tree().process_frame
		t += Performance.get_monitor(Performance.TIME_PROCESS)
		f += get_process_delta_time()
	return "process %.2f ms | quadro %.2f ms" % [t / 120.0 * 1000.0, f / 120.0 * 1000.0]

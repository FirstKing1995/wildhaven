class_name PlayerInteraction
extends Node
## Mira do jogador: descobre o que esta na frente, mostra a dica e aplica a interacao
## (cortar, pegar, colocar caixa) pelo WorldStreamer.

@export var reach: float = 4.0

var player: Player
var _last_hint := ""
var _hint_timer := 0.0


func _unhandled_input(event: InputEvent) -> void:
	if player == null or get_tree().paused:
		return
	if event.is_action_pressed(&"interagir"):
		try_interact()
	elif event.is_action_pressed(&"colocar_caixa"):
		try_place_box()


func _physics_process(delta: float) -> void:
	if player == null or player.autopilot:
		return
	# A dica nao precisa ser recalculada todo quadro.
	_hint_timer -= delta
	if _hint_timer <= 0.0:
		_hint_timer = 0.1
		_update_hint()


func look_hit(max_dist: float = -1.0) -> Dictionary:
	var dist := max_dist if max_dist > 0.0 else (reach * 2.0 if player.flying else reach)
	var cam := player.camera
	var from := cam.global_position
	var to := from - cam.global_basis.z * dist
	var q := PhysicsRayQueryParameters3D.create(from, to,
		CellRuntime.LAYER_WORLD | CellRuntime.LAYER_INTERACT | CellRuntime.LAYER_BUILD, [player.get_rid()])
	return player.get_world_3d().direct_space_state.intersect_ray(q)


func try_interact() -> Dictionary:
	if player.streamer == null:
		return {}
	var info := player.streamer.resolve_hit(look_hit())
	var gained := player.streamer.interact(info)
	if not gained.is_empty():
		player.carried[gained.item] = player.carried.get(gained.item, 0) + gained.amount
		EventBus.notice.emit("+%d %s" % [gained.amount, gained.item])
	return gained


func try_place_box() -> void:
	var hit := look_hit(reach * 1.5)
	if hit.is_empty() or player.streamer == null:
		return
	player.streamer.place_box(hit.position, player.rotation.y)


func _update_hint() -> void:
	var text := ""
	if player.streamer:
		var info := player.streamer.resolve_hit(look_hit())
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
		player.hint_changed.emit(text)

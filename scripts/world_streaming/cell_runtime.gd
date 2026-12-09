class_name CellRuntime
extends Node3D
## Uma celula carregada: desenha os objetos com MultiMesh (por pedaco de 64 m e por tipo),
## cria a colisao direto no PhysicsServer (sem um no por arvore) e mostra os objetos
## colocados pelo jogador. Nao guarda estado de jogo: le CellData + WorldState.

enum Level { NONE, FAR, VISUAL, FULL }

const LAYER_WORLD := 1 << 0
const LAYER_INTERACT := 1 << 2
const LAYER_BUILD := 1 << 4

## Formas de colisao compartilhadas por tipo (uma capsula por tipo para o jogo todo).
static var _shapes: Dictionary = {}

var cell: Vector2i
var level: Level = Level.NONE
var data: CellData

var _chunk_of: PackedByteArray = PackedByteArray()
var _chunk_nodes: Dictionary = {}       # chunk -> Array[MultiMeshInstance3D]
var _solid_body: RID
var _soft_body: RID
var _shape_owner: Dictionary = {}       # body RID -> PackedInt32Array (indice da forma -> id local)
var _shape_of_local: Dictionary = {}    # id local -> [body RID, indice da forma]
var _placed_nodes: Dictionary = {}      # uid -> Node3D
var live_objects: int = 0

const PHYSICS_BATCH := 64
var _step: int = 0
var _physics_next: int = 0


func setup(p_cell: Vector2i, p_data: CellData, p_level: Level) -> void:
	cell = p_cell
	data = p_data
	level = p_level
	name = WorldGrid.cell_key(cell)
	_chunk_of.resize(data.count())
	var origin := WorldGrid.cell_origin(cell)
	for i in data.count():
		var local := data.positions[i] - origin
		var cx := clampi(int(local.x / WorldGrid.CHUNK_SIZE), 0, WorldGrid.CHUNKS_PER_SIDE - 1)
		var cz := clampi(int(local.z / WorldGrid.CHUNK_SIZE), 0, WorldGrid.CHUNKS_PER_SIDE - 1)
		_chunk_of[i] = cz * WorldGrid.CHUNKS_PER_SIDE + cx


## Monta tudo de uma vez (inicio do jogo, testes).
func build() -> void:
	while not build_until(Time.get_ticks_usec() + 60_000_000):
		pass


## Monta em passos pequenos ate o prazo (em microssegundos). Devolve true quando terminou.
## Passos: 16 pedacos visuais, depois colisao em lotes, depois objetos colocados.
func build_until(deadline_usec: int) -> bool:
	if level == Level.FAR:
		_build_distant()
		_count_live()
		return true
	var chunks := WorldGrid.CHUNKS_PER_SIDE * WorldGrid.CHUNKS_PER_SIDE
	while Time.get_ticks_usec() < deadline_usec:
		if _step < chunks:
			_build_chunk(_step)
			_step += 1
		elif level == Level.FULL and _physics_next < data.count():
			if _physics_next == 0:
				_create_bodies()
			var end := mini(_physics_next + PHYSICS_BATCH, data.count())
			for i in range(_physics_next, end):
				var t := current_type(i)
				if t >= 0:
					_add_shape(i, t)
			_physics_next = end
		else:
			for entry: Dictionary in WorldState.placed_in(cell):
				spawn_placed(entry)
			_count_live()
			return true
	return false


func current_type(local: int) -> int:
	if WorldState.is_removed(cell, local):
		return -1
	return WorldState.type_override(cell, local, data.types[local])


## Celula distante: uma MultiMesh por tipo para a celula inteira, so tipos visible_distant.
func _build_distant() -> void:
	for n: Node in _chunk_nodes.get(-1, []):
		n.queue_free()
	var by_type: Dictionary = {}
	for i in data.count():
		var t := current_type(i)
		if t < 0:
			continue
		var ot := WorldObjectRegistry.get_type(t)
		if ot == null or not ot.visible_distant:
			continue
		# Mantem so uma parte, sempre a mesma (sorteio fixo pelo indice), um pouco maior.
		if float((i * 2654435761) % 1000) / 1000.0 >= ot.distant_keep:
			continue
		var s := data.scales[i] * 1.12
		if not by_type.has(t):
			by_type[t] = []
		by_type[t].append(Transform3D(Basis(Vector3.UP, data.yaws[i]).scaled(Vector3(s, s, s)),
			data.positions[i] + Vector3(0.0, ot.mesh_offset_y * s, 0.0)))
	var nodes: Array = []
	for t: int in by_type:
		var ot := WorldObjectRegistry.get_type(t)
		nodes.append(_make_mmi(ot.mesh_distant if ot.mesh_distant else ot.mesh_far, by_type[t], 0.0, 0.0, false))
	_chunk_nodes[-1] = nodes


## Reaplica um objeto que mudou (cortado, coletado).
func refresh_object(local: int) -> void:
	if level == Level.FAR:
		_build_distant()
		_count_live()
		return
	_build_chunk(_chunk_of[local])
	if level == Level.FULL and _solid_body.is_valid():
		if _shape_of_local.has(local):
			var ref: Array = _shape_of_local[local]
			PhysicsServer3D.body_set_shape_disabled(ref[0], ref[1], true)
			_shape_of_local.erase(local)
		var t := current_type(local)
		if t >= 0:
			_add_shape(local, t)
	_count_live()


func local_from_shape(body: RID, shape_index: int) -> int:
	var owners: PackedInt32Array = _shape_owner.get(body, PackedInt32Array())
	if shape_index < 0 or shape_index >= owners.size():
		return -1
	return owners[shape_index]


func owns_body(body: RID) -> bool:
	return _shape_owner.has(body)


func spawn_placed(entry: Dictionary) -> void:
	if _placed_nodes.has(entry.uid):
		return
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD | LAYER_INTERACT | LAYER_BUILD
	body.collision_mask = 0
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.8, 0.8, 0.8)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.38, 0.2)
	box.material = mat
	mesh.mesh = box
	var shape := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box.size
	shape.shape = bs
	body.add_child(mesh)
	body.add_child(shape)
	body.set_meta(&"placed_uid", entry.uid)
	body.set_meta(&"placed_cell", cell)
	add_child(body)
	body.global_position = entry.pos + Vector3(0, 0.4, 0)
	body.rotation.y = entry.yaw
	_placed_nodes[entry.uid] = body


func despawn_placed(uid: int) -> void:
	if _placed_nodes.has(uid):
		_placed_nodes[uid].queue_free()
		_placed_nodes.erase(uid)


func placed_count() -> int:
	return _placed_nodes.size()


func is_placed_spawned(uid: int) -> bool:
	return _placed_nodes.has(uid)


func is_shape_active(local: int) -> bool:
	return _shape_of_local.has(local)


func release() -> void:
	_free_bodies()
	_shape_owner.clear()
	_shape_of_local.clear()
	queue_free()


func _free_bodies() -> void:
	if _solid_body.is_valid():
		PhysicsServer3D.free_rid(_solid_body)
		_solid_body = RID()
	if _soft_body.is_valid():
		PhysicsServer3D.free_rid(_soft_body)
		_soft_body = RID()


func _exit_tree() -> void:
	_free_bodies()


# --- Visual ---

func _build_chunk(chunk: int) -> void:
	for n: Node in _chunk_nodes.get(chunk, []):
		n.queue_free()
	var by_type: Dictionary = {}   # tipo -> Array[Transform3D]
	for i in data.count():
		if _chunk_of[i] != chunk:
			continue
		var t := current_type(i)
		if t < 0:
			continue
		var ot := WorldObjectRegistry.get_type(t)
		if ot == null:
			continue
		var s := data.scales[i]
		var xf := Transform3D(Basis(Vector3.UP, data.yaws[i]).scaled(Vector3(s, s, s)),
			data.positions[i] + Vector3(0.0, ot.mesh_offset_y * s, 0.0))
		if not by_type.has(t):
			by_type[t] = []
		by_type[t].append(xf)
	var nodes: Array = []
	for t: int in by_type:
		var ot := WorldObjectRegistry.get_type(t)
		if level == Level.FULL:
			var near_end := ot.near_end * GameSettings.detail_scale()
			# Sombra por "procuracao" (truque de Skyrim e GTA V): a arvore de perto e desenhada
			# sem sombra e a versao simples (18% dos triangulos) projeta a sombra no lugar dela.
			# Perfil de 09/12: as sombras das arvores custavam ~110 ms na floresta (R7 240).
			var proxy := ot.cast_shadows_near and ot.mesh_mid != null
			nodes.append(_make_mmi(ot.mesh_near, by_type[t], 0.0, near_end, ot.cast_shadows_near and not proxy))
			if proxy:
				var p := _make_mmi(ot.mesh_mid, by_type[t], 0.0, near_end, true)
				p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				nodes.append(p)
			var far_begin := near_end
			if ot.mesh_mid != null and ot.mid_end > ot.near_end:
				far_begin = ot.mid_end * GameSettings.detail_scale()
				nodes.append(_make_mmi(ot.mesh_mid, by_type[t], near_end, far_begin, ot.cast_shadows_mid))
			nodes.append(_make_mmi(ot.mesh_far, by_type[t], far_begin, ot.far_end, ot.cast_shadows_far))
		else:
			nodes.append(_make_mmi(ot.mesh_far, by_type[t], 0.0, ot.far_end, ot.cast_shadows_far))
	_chunk_nodes[chunk] = nodes


func _make_mmi(mesh: Mesh, xforms: Array, range_begin: float, range_end: float, shadows: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for k in xforms.size():
		mm.set_instance_transform(k, xforms[k])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_begin = range_begin
	mmi.visibility_range_end = range_end
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


# --- Fisica ---

func _create_bodies() -> void:
	var space := get_world_3d().space
	_solid_body = _new_body(space, LAYER_WORLD | LAYER_INTERACT)
	_soft_body = _new_body(space, LAYER_INTERACT)


## Libera as formas compartilhadas (ao fechar o jogo).
static func free_shared_shapes() -> void:
	for rid: RID in _shapes.values():
		PhysicsServer3D.free_rid(rid)
	_shapes.clear()


func _new_body(space: RID, layer: int) -> RID:
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(body, space)
	PhysicsServer3D.body_set_collision_layer(body, layer)
	PhysicsServer3D.body_set_collision_mask(body, 0)
	PhysicsServer3D.body_attach_object_instance_id(body, get_instance_id())
	_shape_owner[body] = PackedInt32Array()
	return body


func _add_shape(local: int, type_id: int) -> void:
	var ot := WorldObjectRegistry.get_type(type_id)
	if ot == null or not ot.has_collision:
		return
	var body := _solid_body if ot.blocks_movement else _soft_body
	var xf := Transform3D(Basis(), data.positions[local] + Vector3(0.0, ot.collision_height * 0.5, 0.0))
	PhysicsServer3D.body_add_shape(body, _shape_for(ot), xf)
	var owners: PackedInt32Array = _shape_owner[body]
	owners.append(local)
	_shape_owner[body] = owners
	_shape_of_local[local] = [body, owners.size() - 1]


static func _shape_for(ot: WorldObjectType) -> RID:
	if not _shapes.has(ot.type_id):
		var rid := PhysicsServer3D.capsule_shape_create()
		PhysicsServer3D.shape_set_data(rid, {"radius": ot.collision_radius,
			"height": maxf(ot.collision_height, ot.collision_radius * 2.0)})
		_shapes[ot.type_id] = rid
	return _shapes[ot.type_id]


func _count_live() -> void:
	live_objects = 0
	for i in data.count():
		if current_type(i) >= 0:
			live_objects += 1

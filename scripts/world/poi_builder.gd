class_name PoiBuilder
extends RefCounted
## Monta os pontos de interesse com pecas simples (caixas, cilindros, pedras geradas).
## Provisorio: na fase de arte cada tipo vira uma cena feita no Blender, com o mesmo id.
## Cada funcao recebe o no raiz (ja posicionado no centro do lugar, no chao) e o contexto
## { ground: Callable(Vector3) -> float, map: Dictionary }.

const STONE := Color(0.52, 0.51, 0.48)
const WOOD := Color(0.42, 0.30, 0.20)
const WOOD_OLD := Color(0.36, 0.30, 0.25)
const CLOTH := Color(0.55, 0.47, 0.34)
const ASH := Color(0.12, 0.11, 0.10)

static var _mats: Dictionary = {}
static var _rock_mesh: Mesh


static func build(root: Node3D, poi: Dictionary, ctx: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(poi.id)
	match poi.tipo:
		"acampamento": _camp(root, rng)
		"rocha_partida": _split_rock(root)
		"cabana": _cabin(root, rng)
		"torre": _tower(root, rng)
		"pier": _pier(root, poi, ctx)
		"ruinas": _ruins(root, rng)
		"cachoeira": _falls(root, rng)
		"margem": _cairn(root, Vector3.ZERO, rng, false)
		"passarela": _boardwalk(root, poi, ctx, rng)
		"marco": _cairn(root, Vector3.ZERO, rng, true)
		"ponte": _bridge(root, poi, ctx)


# --- Pecas ---

static func mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.9
		_mats[key] = m
	return _mats[key]


## Caixa solida (com colisao). 'rot' em graus.
static func box(parent: Node3D, pos: Vector3, size: Vector3, col: Color, rot := Vector3.ZERO,
		solid := true) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var shape := BoxShape3D.new()
	shape.size = size
	return _piece(parent, pos, rot, mesh, shape if solid else null, col)


static func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, col: Color,
		rot := Vector3.ZERO, sides := 8, solid := true) -> Node3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	return _piece(parent, pos, rot, mesh, shape if solid else null, col)


static func rock(parent: Node3D, pos: Vector3, scale: Vector3, yaw: float) -> Node3D:
	if _rock_mesh == null:
		_rock_mesh = load("res://data/world/modelos/pedra_perto.res")
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.position = pos
	body.rotation.y = yaw
	var mi := MeshInstance3D.new()
	mi.mesh = _rock_mesh
	mi.scale = scale
	mi.visibility_range_end = 900.0
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = _rock_mesh.create_convex_shape()
	cs.scale = scale
	body.add_child(cs)
	body.set_meta(&"superficie", &"rocha")
	parent.add_child(body)
	return body


static func _piece(parent: Node3D, pos: Vector3, rot: Vector3, mesh: Mesh, shape: Shape3D, col: Color) -> Node3D:
	var node: Node3D
	if shape:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		body.set_meta(&"superficie", &"rocha" if col == STONE else &"madeira")
		node = body
	else:
		node = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(col)
	mi.visibility_range_end = 700.0
	node.add_child(mi)
	node.position = pos
	node.rotation_degrees = rot
	parent.add_child(node)
	return node


# --- Lugares ---

static func _camp(root: Node3D, rng: RandomNumberGenerator) -> void:
	cylinder(root, Vector3(0, 0.02, 0), 0.75, 0.06, ASH, Vector3.ZERO, 10, false)
	for i in 8:
		var a := TAU * i / 8.0
		box(root, Vector3(cos(a) * 0.95, 0.12, sin(a) * 0.95), Vector3(0.35, 0.25, 0.28), STONE,
			Vector3(0, rad_to_deg(-a) + rng.randf_range(-15, 15), 0))
	cylinder(root, Vector3(0, 0.25, 2.6), 0.22, 2.2, WOOD, Vector3(0, 10, 90))
	cylinder(root, Vector3(2.4, 0.25, 0.3), 0.22, 2.0, WOOD, Vector3(0, 80, 90))
	# Barraca de lona (prisma) com uma lona caida ao lado.
	var tent := PrismMesh.new()
	tent.size = Vector3(3.2, 2.2, 3.4)
	var t := MeshInstance3D.new()
	t.mesh = tent
	t.material_override = mat(CLOTH)
	t.position = Vector3(-3.8, 1.1, -2.0)
	t.rotation_degrees = Vector3(0, 25, 0)
	t.visibility_range_end = 700.0
	root.add_child(t)
	box(root, Vector3(-3.8, 1.1, -2.0), Vector3(2.4, 2.2, 3.2), CLOTH, Vector3(0, 25, 0), true).get_child(1).visible = false
	# Tripe de galhos sobre a fogueira: le-se de longe.
	for i in 3:
		var a := TAU * i / 3.0
		cylinder(root, Vector3(cos(a) * 0.55, 1.05, sin(a) * 0.55), 0.04, 2.3, WOOD,
			Vector3(rad_to_deg(sin(a)) * -0.3, 0, rad_to_deg(cos(a)) * 0.3), 5, false)
	box(root, Vector3(1.8, 0.3, -2.2), Vector3(0.7, 0.6, 0.5), WOOD_OLD, Vector3(0, 30, 0))


static func _split_rock(root: Node3D) -> void:
	rock(root, Vector3(-1.9, -0.6, 0), Vector3(3.4, 5.5, 3.0), 0.3)
	rock(root, Vector3(1.9, -0.6, 0.2), Vector3(3.2, 5.2, 3.1), 2.9)
	rock(root, Vector3(0.2, -0.1, 3.0), Vector3(0.9, 0.7, 0.8), 1.0)


static func _cabin(root: Node3D, rng: RandomNumberGenerator) -> void:
	var w := 5.0
	var d := 4.0
	var h := 2.5
	var t := 0.25
	box(root, Vector3(0, 0.1, 0), Vector3(w, 0.2, d), WOOD_OLD)
	# Fundos e laterais.
	box(root, Vector3(0, h * 0.5, -d * 0.5), Vector3(w, h, t), WOOD)
	box(root, Vector3(-w * 0.5, h * 0.5, 0), Vector3(t, h, d), WOOD)
	# Lateral direita com janela.
	box(root, Vector3(w * 0.5, h * 0.5, -1.3), Vector3(t, h, 1.4), WOOD)
	box(root, Vector3(w * 0.5, h * 0.5, 1.3), Vector3(t, h, 1.4), WOOD)
	box(root, Vector3(w * 0.5, 0.45, 0), Vector3(t, 0.9, 1.2), WOOD)
	box(root, Vector3(w * 0.5, 2.25, 0), Vector3(t, 0.5, 1.2), WOOD)
	# Frente com porta (vao de 1,1 m) e parte de cima quebrada.
	box(root, Vector3(-1.5, h * 0.5, d * 0.5), Vector3(2.0, h, t), WOOD)
	box(root, Vector3(1.6, 0.9, d * 0.5), Vector3(1.8, 1.8, t), WOOD)
	box(root, Vector3(-0.0, 2.3, d * 0.5), Vector3(1.1, 0.4, t), WOOD)
	# Telhado de duas aguas, um lado com buraco.
	box(root, Vector3(0, h + 0.75, -1.05), Vector3(w + 0.6, 0.12, 2.5), WOOD_OLD, Vector3(-32, 0, 0))
	box(root, Vector3(-1.2, h + 0.75, 1.05), Vector3(3.2, 0.12, 2.5), WOOD_OLD, Vector3(32, 0, 0))
	# Dentro: mesa, banco e estrado de cama.
	box(root, Vector3(1.3, 0.55, -1.0), Vector3(1.2, 0.1, 0.8), WOOD)
	box(root, Vector3(1.3, 0.25, -1.0), Vector3(0.1, 0.5, 0.1), WOOD)
	box(root, Vector3(-1.4, 0.35, -1.2), Vector3(1.9, 0.3, 0.9), WOOD_OLD)
	# Lenha empilhada do lado de fora.
	for i in 6:
		cylinder(root, Vector3(-w * 0.5 - 0.6, 0.15 + (i / 3) * 0.28, -1.0 + (i % 3) * 0.3), 0.13, 1.1,
			WOOD, Vector3(90, 0, rng.randf_range(-4, 4)), 6)


static func _tower(root: Node3D, rng: RandomNumberGenerator) -> void:
	var core := 2.1
	var height := 6.0
	cylinder(root, Vector3(0, height * 0.5, 0), core, height, STONE, Vector3.ZERO, 10)
	# Escada em espiral por fora: degraus de 30 cm (o jogador sobe ate 42 cm).
	var steps := int(height / 0.3)
	for i in steps:
		var a := deg_to_rad(i * 21.0)
		var y := 0.3 * (i + 1)
		var r := core + 0.55
		box(root, Vector3(cos(a) * r, y - 0.15, sin(a) * r), Vector3(1.1, 0.3, 0.75), STONE,
			Vector3(0, -rad_to_deg(a), 0))
	# Plataforma no topo com mureta quebrada.
	cylinder(root, Vector3(0, height + 0.1, 0), core + 0.9, 0.2, STONE, Vector3.ZERO, 12)
	for i in 12:
		if rng.randf() < 0.35:
			continue
		var a := TAU * i / 12.0
		var r := core + 0.75
		box(root, Vector3(cos(a) * r, height + 0.6, sin(a) * r), Vector3(0.9, rng.randf_range(0.5, 0.9), 0.3),
			STONE, Vector3(0, -rad_to_deg(a) + 90, 0))
	for c in root.get_children():
		for m in c.get_children():
			if m is MeshInstance3D:
				m.visibility_range_end = 2500.0


static func _pier(root: Node3D, poi: Dictionary, ctx: Dictionary) -> void:
	var lake := _nearest_lake(ctx.map, Vector2(poi.x, poi.z))
	var deck_y: float = lake.nivel + 0.6 - poi.y
	var dir := (Vector2(lake.x, lake.z) - Vector2(poi.x, poi.z)).normalized()
	var yaw := rad_to_deg(atan2(dir.x, dir.y))
	var pier := Node3D.new()
	pier.rotation_degrees.y = yaw
	root.add_child(pier)
	for i in 8:
		var z := -2.0 + i * 2.0
		box(pier, Vector3(0, deck_y, z), Vector3(2.0, 0.12, 1.9), WOOD_OLD)
		for sx in [-0.9, 0.9]:
			cylinder(pier, Vector3(sx, deck_y - 1.5, z), 0.1, 3.0, WOOD, Vector3.ZERO, 6, false)
	box(root, Vector3(1.6, 0.25, -1.0), Vector3(1.0, 0.5, 0.4), WOOD, Vector3(0, 40, 0))


static func _ruins(root: Node3D, rng: RandomNumberGenerator) -> void:
	# Duas paredes em L, com alturas quebradas, e blocos caidos.
	for i in 9:
		var hh := rng.randf_range(0.6, 3.2)
		box(root, Vector3(-6.0 + i * 1.4, hh * 0.5, -4.0), Vector3(1.35, hh, 0.7), STONE)
	for i in 6:
		var hh := rng.randf_range(0.4, 2.6)
		box(root, Vector3(-6.4, hh * 0.5, -2.6 + i * 1.4), Vector3(0.7, hh, 1.35), STONE)
	for i in 10:
		var p := Vector3(rng.randf_range(-5.0, 5.0), 0.2, rng.randf_range(-3.0, 5.0))
		box(root, p, Vector3(0.8, 0.45, 0.6), STONE, Vector3(rng.randf_range(-10, 10), rng.randf() * 180, rng.randf_range(-10, 10)))
	cylinder(root, Vector3(2.5, 0.9, 1.0), 0.45, 1.8, STONE, Vector3.ZERO, 10)
	cylinder(root, Vector3(4.0, 0.35, 1.2), 0.45, 1.7, STONE, Vector3(90, 30, 0), 10)


static func _falls(root: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 4:
		var a := rng.randf() * TAU
		rock(root, Vector3(cos(a) * 14.0, -0.5, sin(a) * 14.0), Vector3.ONE * rng.randf_range(1.5, 2.6), a)


static func _cairn(root: Node3D, at: Vector3, rng: RandomNumberGenerator, flag: bool) -> void:
	var y := 0.0
	for i in 5:
		var s := 1.0 - i * 0.16
		box(root, at + Vector3(rng.randf_range(-0.05, 0.05), y + 0.2 * s, 0), Vector3(0.9 * s, 0.4 * s, 0.8 * s),
			STONE, Vector3(0, rng.randf() * 90, 0))
		y += 0.4 * s
	if flag:
		cylinder(root, at + Vector3(0, y + 1.0, 0), 0.04, 2.0, WOOD, Vector3.ZERO, 5, false)
		box(root, at + Vector3(0.45, y + 1.6, 0), Vector3(0.8, 0.5, 0.02), Color(0.55, 0.2, 0.15), Vector3.ZERO, false)


static func _boardwalk(root: Node3D, poi: Dictionary, ctx: Dictionary, rng: RandomNumberGenerator) -> void:
	var ground: Callable = ctx.ground
	var pos := Vector3(-14, 0, 0)
	var dir := Vector3(1, 0, 0.2).normalized()
	for i in 16:
		var world := Vector3(poi.x, 0, poi.z) + pos
		var y: float = ground.call(world) - poi.y + 0.45
		var yaw := rad_to_deg(atan2(dir.x, dir.z))
		if rng.randf() > 0.12:   # algumas tabuas faltando
			box(root, Vector3(pos.x, y, pos.z), Vector3(1.4, 0.08, 1.8), WOOD_OLD, Vector3(0, yaw, rng.randf_range(-3, 3)))
		pos += dir * 1.85
		dir = dir.rotated(Vector3.UP, rng.randf_range(-0.12, 0.12))


static func _bridge(root: Node3D, poi: Dictionary, ctx: Dictionary) -> void:
	var river := _nearest_river_dir(ctx.map, Vector2(poi.x, poi.z))
	var across: Vector2 = river.dir.orthogonal()
	var yaw := rad_to_deg(atan2(across.x, across.y))
	var br := Node3D.new()
	br.rotation_degrees.y = yaw
	root.add_child(br)
	var half: float = river.w + 4.0
	var top: float = river.nivel - poi.y + 1.6
	box(br, Vector3(0, top - 1.0, -half), Vector3(3.0, 2.2, 2.0), STONE)
	box(br, Vector3(0, top - 1.0, half), Vector3(3.0, 2.2, 2.0), STONE)
	# Metade da ponte ainda de pe; a outra metade caida na agua.
	for i in 4:
		box(br, Vector3(0, top + 0.1, -half + 1.4 + i * 1.6), Vector3(2.4, 0.12, 1.5), WOOD_OLD)
	box(br, Vector3(0.3, top - 1.1, half - 3.5), Vector3(2.4, 0.12, 5.0), WOOD_OLD, Vector3(-20, 8, 0))


static func _nearest_lake(map: Dictionary, p: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	for l in map.get("lagos", []):
		var d := p.distance_to(Vector2(l.x, l.z)) - float(l.r)
		if d < bd:
			bd = d
			best = l
	return best


static func _nearest_river_dir(map: Dictionary, p: Vector2) -> Dictionary:
	var best := {"dir": Vector2.RIGHT, "w": 5.0, "nivel": 0.0}
	var bd := INF
	for r in map.get("rios", []):
		var pts: Array = r.pontos
		for k in pts.size() - 1:
			var a := Vector2(pts[k][0], pts[k][1])
			var d := p.distance_to(a)
			if d < bd:
				bd = d
				var b := Vector2(pts[k + 1][0], pts[k + 1][1])
				best = {"dir": (b - a).normalized(), "w": float(r.w), "nivel": float(pts[k][2])}
	return best

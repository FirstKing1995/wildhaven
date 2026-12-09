class_name GrassField
extends Node3D
## Grama em tufos ao redor do jogador. Nao e salva: e enfeite, gerada de novo pela posicao.
## Ladrilhos de 16 m (um MultiMesh cada, para o Godot descartar o que esta fora da tela);
## monta no maximo um ladrilho por quadro.
## Tufo so nasce onde o mapa de cores do chao e verde (nao em trilha, praia, rocha ou neve).
##
## Dois aneis (ideia do "grass LOD" dos mods de Skyrim):
##   perto  -> tufo cheio (9 folhas) e muitos tufos;
##   longe  -> tufo leve (4 folhas mais largas) e menos tufos, que de longe parece igual.
## Manchas de ruido decidem onde a grama e mais alta e onde e mais seca (ideia de
## "clumping" da grama de Ghost of Tsushima).

const TILE := 16.0
## Por qualidade (Baixo, Medio, Alto, Ultra).
const RADIUS := [2, 3, 4, 5]          # raio total, em ladrilhos
const NEAR_RADIUS := [0, 1, 1, 2]     # ate onde vai o tufo cheio
const PER_TILE_NEAR := [0, 650, 850, 1100]
const PER_TILE_FAR := [260, 320, 420, 520]

## Enfeites miudos (flores, trevos, pedrinhas, cogumelos) sorteados junto com a grama.
## Tentativas por ladrilho perto; longe so as flores, com metade.
const DETAIL_TRIES := [80, 160, 220, 300]
const DETAIL_DIR := "res://data/world/modelos/detalhes/"
## Flores sao feitas por codigo (_make_flowers): as do pacote viravam pontinhos ao simplificar.
## Cores das petalas: branco, amarelo, lilas (como nas referencias pintadas).
const PETALS := [Color(1.0, 0.98, 0.94), Color(1.0, 0.98, 0.94), Color(1.0, 0.86, 0.3), Color(0.78, 0.7, 1.0)]
## nome -> onde nasce: "campo" (verde claro), "mata" (verde escuro), "qualquer"
const DETAILS := {
	"trevo": "mata",
	"pedrinha_1": "qualquer", "pedrinha_2": "qualquer", "cogumelo": "mata",
}

var terrain: Terrain3D
var target: Node3D
var _tiles := {}          # Vector2i -> [MultiMeshInstance3D, lod]
var _mesh_full: ArrayMesh
var _mesh_lite: ArrayMesh
var _material: ShaderMaterial
var _quality := -1
var _patch := FastNoiseLite.new()
var _flowers := FastNoiseLite.new()
var _detail_meshes := {}   # nome -> Mesh
var _flower_mesh: ArrayMesh
var _flower_mat: ShaderMaterial
## Contagem de enfeites montados (para os testes).
static var detail_counts := {}


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/grama.gdshader")
	_mesh_full = _make_clump(14, 0.022, 0.036, 0.38, 1995)
	_mesh_lite = _make_clump(6, 0.045, 0.065, 0.45, 7)
	_patch.seed = 41
	_patch.frequency = 0.035
	_patch.fractal_octaves = 2
	_flowers.seed = 77
	_flowers.frequency = 0.05
	_flower_mesh = FlowerMesh.build()
	_flower_mat = ShaderMaterial.new()
	_flower_mat.shader = preload("res://shaders/flor.gdshader")
	for d: String in DETAILS:
		var p := DETAIL_DIR + d + ".res"
		if ResourceLoader.exists(p):
			_detail_meshes[d] = load(p)
	GameSettings.changed.connect(_on_settings)
	_on_settings()


func _on_settings() -> void:
	if GameSettings.quality == _quality:
		return
	_quality = GameSettings.quality
	var r: float = (RADIUS[_quality] + 0.5) * TILE
	_material.set_shader_parameter("fade_end", r)
	_material.set_shader_parameter("fade_start", r * 0.6)
	_flower_mat.set_shader_parameter("fade_end", r)
	for t: Array in _tiles.values():
		t[0].queue_free()
	_tiles.clear()


func _lod_for(d: int) -> int:
	return 0 if d <= NEAR_RADIUS[_quality] and PER_TILE_NEAR[_quality] > 0 else 1


func _process(_delta: float) -> void:
	if target == null or terrain == null or terrain.data == null:
		return
	var p := target.global_position
	RenderingServer.global_shader_parameter_set(&"wh_player_pos", p)
	var center := Vector2i(floori(p.x / TILE), floori(p.z / TILE))
	var r: int = RADIUS[_quality]
	# Solta os ladrilhos que ficaram longe.
	for key: Vector2i in _tiles.keys():
		if absi(key.x - center.x) > r + 1 or absi(key.y - center.y) > r + 1:
			_tiles[key][0].queue_free()
			_tiles.erase(key)
	# Monta (ou troca de anel) o ladrilho mais perto do jogador que precisa.
	var best := Vector2i.ZERO
	var best_d := INF
	var best_lod := 0
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := center + Vector2i(dx, dz)
			var lod := _lod_for(maxi(absi(dx), absi(dz)))
			if _tiles.has(k) and _tiles[k][1] == lod:
				continue
			var d := float(dx * dx + dz * dz)
			if d < best_d:
				best_d = d
				best = k
				best_lod = lod
	if best_d < INF:
		if _tiles.has(best):
			_tiles[best][0].queue_free()
		_tiles[best] = [_build_tile(best, best_lod), best_lod]


func _build_tile(key: Vector2i, lod: int) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var n: int = PER_TILE_NEAR[_quality] if lod == 0 else PER_TILE_FAR[_quality]
	var lite_scale := 1.0 if lod == 0 else 1.25
	for i in n:
		var x := (key.x + rng.randf()) * TILE
		var z := (key.y + rng.randf()) * TILE
		var yaw := rng.randf() * TAU
		var s := rng.randf_range(0.7, 1.3) * lite_scale
		var keep := rng.randf()
		var jitter := rng.randf()
		var pos := Vector3(x, 0.0, z)
		var h := terrain.data.get_height(pos)
		if is_nan(h):
			continue
		var c := terrain.data.get_color(pos)
		if is_nan(c.r) or is_nan(c.g) or is_nan(c.b):
			continue
		c = Color(clampf(c.r, 0.0, 1.5), clampf(c.g, 0.0, 1.5), clampf(c.b, 0.0, 1.5), 1.0)
		var green := smoothstep(0.0, 0.08, c.g - c.r)
		if keep > green:
			continue
		var nrm := terrain.data.get_normal(pos)
		if is_nan(nrm.y) or nrm.y < 0.82:
			continue
		# Manchas: -1..1. Alto = touceira alta e verde; baixo = grama baixa e seca.
		var m := _patch.get_noise_2d(x, z)
		var tall := remap(m, -0.6, 0.6, 0.65, 1.55)
		var dry := clampf(remap(m, 0.05, -0.55, 0.0, 1.0) + (jitter - 0.5) * 0.3, 0.0, 1.0)
		var hs := s * clampf(tall, 0.55, 1.6) * rng.randf_range(0.85, 1.15)
		# Nas manchas de flores a grama e mais baixa, para as flores aparecerem.
		hs *= lerpf(1.0, 0.6, smoothstep(-0.1, 0.25, _flowers.get_noise_2d(x, z)))
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(s, hs, s))
		xforms.append(Transform3D(b, Vector3(x, h - 0.03, z)))
		c.a = dry
		colors.append(c)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh_full if lod == 0 else _mesh_lite
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.material_override = _material
	add_child(mmi)
	_build_details(mmi, key, lod)
	return mmi


## Enfeites do ladrilho, como filhos do MultiMesh da grama (somem junto com ele).
func _build_details(parent: Node3D, key: Vector2i, lod: int) -> void:
	if _flower_mesh == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) ^ 0x5bd1
	var tries: int = DETAIL_TRIES[_quality] / (1 if lod == 0 else 2)
	var by_kind := {}
	for i in tries:
		var x := (key.x + rng.randf()) * TILE
		var z := (key.y + rng.randf()) * TILE
		var yaw := rng.randf() * TAU
		var roll := rng.randf()
		var pick := rng.randf()
		var sc := rng.randf_range(0.85, 1.25)
		var pos := Vector3(x, 0.0, z)
		var h := terrain.data.get_height(pos)
		var c := terrain.data.get_color(pos)
		if is_nan(h) or is_nan(c.r) or is_nan(c.g):
			continue
		var nrm := terrain.data.get_normal(pos)
		if is_nan(nrm.y) or nrm.y < 0.75:
			continue
		var green := c.g - c.r
		var lum := (c.r + c.g + c.b) / 3.0
		var flowers := _flowers.get_noise_2d(x, z)
		var kind := ""
		if green > 0.06 and lum > 0.38 and flowers > 0.0 and roll < 0.95:
			kind = "flores"
		elif lod == 0 and green > 0.06 and lum <= 0.38 and roll < 0.45:
			kind = "trevo" if pick < 0.85 else "cogumelo"
		elif lod == 0 and roll < 0.12:
			kind = "pedrinha_1" if pick < 0.5 else "pedrinha_2"
		if kind == "" or (kind != "flores" and not _detail_meshes.has(kind)):
			continue
		if not by_kind.has(kind):
			by_kind[kind] = []
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * sc), Vector3(x, h - 0.02, z))
		# Cor da mancha: cada mancha de flores tem uma cor dominante.
		var tone: Color = PETALS[int(absf(flowers) * 37.0 + pick * 1.2) % PETALS.size()]
		by_kind[kind].append([xf, tone])
	for kind: String in by_kind:
		var list: Array = by_kind[kind]
		detail_counts[kind] = detail_counts.get(kind, 0) + list.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = kind == "flores"
		mm.mesh = _flower_mesh if kind == "flores" else _detail_meshes[kind]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			if kind == "flores":
				mm.set_instance_custom_data(i, list[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		if kind == "flores":
			mmi.material_override = _flower_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = (RADIUS[_quality] + 0.5) * TILE
		parent.add_child(mmi)


## Um tufo: folhas finas, cada uma com 2 partes (3 triangulos), curvadas para fora.
## A normal de cada lado da folha aponta um pouco para fora: na luz, a folha plana
## parece arredondada (truque do "Complex Grass" dos mods de Skyrim).
func _make_clump(blades: int, w_min: float, w_max: float, spread: float, seed_value: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for b in blades:
		var ang := TAU * (float(b) + rng.randf_range(-0.4, 0.4)) / float(blades)
		var lean_ang := ang + rng.randf_range(-0.6, 0.6)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var ldir := Vector3(cos(lean_ang), 0.0, sin(lean_ang))
		var side := dir.cross(Vector3.UP).normalized()
		var root := dir * sqrt(rng.randf()) * spread
		var hgt := rng.randf_range(0.28, 0.6)
		var lean := rng.randf_range(0.08, 0.26)
		var w := rng.randf_range(w_min, w_max)
		var p0 := root
		var p1 := root + Vector3.UP * hgt * 0.55 + ldir * lean * 0.35
		var p2 := root + Vector3.UP * hgt + ldir * lean
		var v := [p0 - side * w, p0 + side * w, p1 + side * w * 0.6, p1 - side * w * 0.6, p2]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.55), Vector2(0, 0.55), Vector2(0.5, 1)]
		var face := dir.normalized()
		var nl := (face - side * 0.7 + Vector3.UP * 0.3).normalized()
		var nr := (face + side * 0.7 + Vector3.UP * 0.3).normalized()
		var nrm := [nl, nr, nr, nl, face]
		for k in [0, 1, 2, 0, 2, 3, 3, 2, 4]:
			st.set_normal(nrm[k])
			st.set_uv(uv[k])
			st.add_vertex(v[k])
	return st.commit()

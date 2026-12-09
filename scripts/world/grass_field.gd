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

var terrain: Terrain3D
var target: Node3D
var _tiles := {}          # Vector2i -> [MultiMeshInstance3D, lod]
var _mesh_full: ArrayMesh
var _mesh_lite: ArrayMesh
var _material: ShaderMaterial
var _quality := -1
var _patch := FastNoiseLite.new()


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/grama.gdshader")
	_mesh_full = _make_clump(14, 0.022, 0.036, 0.38, 1995)
	_mesh_lite = _make_clump(6, 0.045, 0.065, 0.45, 7)
	_patch.seed = 41
	_patch.frequency = 0.035
	_patch.fractal_octaves = 2
	GameSettings.changed.connect(_on_settings)
	_on_settings()


func _on_settings() -> void:
	if GameSettings.quality == _quality:
		return
	_quality = GameSettings.quality
	var r: float = (RADIUS[_quality] + 0.5) * TILE
	_material.set_shader_parameter("fade_end", r)
	_material.set_shader_parameter("fade_start", r * 0.6)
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
	return mmi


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

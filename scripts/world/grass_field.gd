class_name GrassField
extends Node3D
## Grama em tufos ao redor do jogador. Nao e salva: e enfeite, gerada de novo pela posicao.
## Ladrilhos de 16 m (um MultiMesh cada); monta no maximo um ladrilho por quadro.
## Tufo so nasce onde o mapa de cores do chao e verde (nao em trilha, praia, rocha ou neve).

const TILE := 16.0
## Por qualidade (Baixo, Medio, Alto, Ultra): raio em ladrilhos e tufos por ladrilho.
const RADIUS := [1, 2, 3, 4]
const PER_TILE := [90, 160, 230, 320]

var terrain: Terrain3D
var target: Node3D
var _tiles := {}          # Vector2i -> MultiMeshInstance3D
var _mesh: ArrayMesh
var _material: ShaderMaterial
var _quality := -1


func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = preload("res://shaders/grama.gdshader")
	_mesh = _make_clump()
	GameSettings.changed.connect(_on_settings)
	_on_settings()


func _on_settings() -> void:
	if GameSettings.quality == _quality:
		return
	_quality = GameSettings.quality
	var r: float = (RADIUS[_quality] + 0.5) * TILE
	_material.set_shader_parameter("fade_end", r)
	_material.set_shader_parameter("fade_start", r * 0.65)
	for t: MultiMeshInstance3D in _tiles.values():
		t.queue_free()
	_tiles.clear()


func _process(_delta: float) -> void:
	if target == null or terrain == null or terrain.data == null:
		return
	var p := target.global_position
	var center := Vector2i(floori(p.x / TILE), floori(p.z / TILE))
	var r: int = RADIUS[_quality]
	# Solta os ladrilhos que ficaram longe.
	for key: Vector2i in _tiles.keys():
		if absi(key.x - center.x) > r + 1 or absi(key.y - center.y) > r + 1:
			_tiles[key].queue_free()
			_tiles.erase(key)
	# Monta o ladrilho que falta mais perto do jogador.
	var best := Vector2i(1 << 30, 0)
	var best_d := INF
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := center + Vector2i(dx, dz)
			if _tiles.has(k):
				continue
			var d := float(dx * dx + dz * dz)
			if d < best_d:
				best_d = d
				best = k
	if best_d < INF:
		_tiles[best] = _build_tile(best)


func _build_tile(key: Vector2i) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var n: int = PER_TILE[_quality]
	for i in n:
		var x := (key.x + rng.randf()) * TILE
		var z := (key.y + rng.randf()) * TILE
		var yaw := rng.randf() * TAU
		var s := rng.randf_range(0.7, 1.35)
		var keep := rng.randf()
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
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s))
		xforms.append(Transform3D(b, Vector3(x, h - 0.03, z)))
		colors.append(c)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _mesh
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


## Um tufo: 7 folhas finas, cada uma com 2 partes (3 triangulos), curvadas para fora.
func _make_clump() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1995
	for b in 7:
		var ang := rng.randf() * TAU
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := dir.cross(Vector3.UP).normalized()
		var root := dir * rng.randf_range(0.0, 0.18)
		var hgt := rng.randf_range(0.35, 0.65)
		var lean := rng.randf_range(0.08, 0.22)
		var w := rng.randf_range(0.035, 0.055)
		var p0 := root
		var p1 := root + Vector3.UP * hgt * 0.55 + dir * lean * 0.35
		var p2 := root + Vector3.UP * hgt + dir * lean
		var v := [p0 - side * w, p0 + side * w, p1 + side * w * 0.6, p1 - side * w * 0.6, p2]
		var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.55), Vector2(0, 0.55), Vector2(0.5, 1)]
		for k in [0, 1, 2, 0, 2, 3, 3, 2, 4]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[k])
			st.add_vertex(v[k])
	return st.commit()

extends SceneTree
## Gera os modelos provisorios da vegetacao e das pedras (Fase 2), em estilo low-poly
## com cor por vertice, direto por codigo (sem asset de terceiros).
## Cada modelo tem versao perto (_perto) e longe (_longe). A origem fica no chao.
##
## Uso: Godot_console.exe --headless --path . --script res://tools/gerar_modelos.gd
## Grava em data/world/modelos/*.res. Sao substituidos por modelos do Blender na fase de arte.

const OUT := "res://data/world/modelos/"

var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var mat: StandardMaterial3D
var mat_double: StandardMaterial3D


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	noise.seed = 77
	noise.frequency = 0.9
	mat = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	mat.vertex_color_is_srgb = true
	ResourceSaver.save(mat, OUT + "material_vegetacao.tres")
	mat = load(OUT + "material_vegetacao.tres")
	mat_double = mat.duplicate()
	mat_double.cull_mode = BaseMaterial3D.CULL_DISABLED
	ResourceSaver.save(mat_double, OUT + "material_folhas_finas.tres")
	mat_double = load(OUT + "material_folhas_finas.tres")

	_save("pinheiro_perto", _pine(true))
	_save("pinheiro_longe", _pine(false))
	_save("folhosa_perto", _broadleaf(true))
	_save("folhosa_longe", _broadleaf(false))
	_save("pinheiro_distante", _pine_distant())
	_save("folhosa_distante", _broadleaf_distant())
	_save("pedra_perto", _rock(true))
	_save("pedra_longe", _rock(false))
	_save("arbusto_perto", _bush(true))
	_save("arbusto_longe", _bush(false))
	_save("toco_perto", _stump(true))
	_save("toco_longe", _stump(false))
	_save("galho_perto", _branch(true))
	_save("galho_longe", _branch(false))
	_save("junco_perto", _reeds(true))
	_save("junco_longe", _reeds(false))
	quit()


func _save(file: String, st: SurfaceTool) -> void:
	st.generate_normals()
	var mesh := st.commit()
	ResourceSaver.save(mesh, OUT + file + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%-16s %5d triangulos" % [file, mesh.surface_get_array_len(0) / 3])


func _begin(m: Material) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	st.set_smooth_group(-1)   # faces planas: visual low-poly
	return st


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)


func _vary(c: Color, amount: float = 0.08) -> Color:
	var f := 1.0 + rng.randf_range(-amount, amount)
	return Color(c.r * f, c.g * f, c.b * f)


## Tronco conico de 'sides' lados.
func _trunk(st: SurfaceTool, base: Vector3, h: float, r0: float, r1: float, sides: int, col: Color) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := base + Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p1 := base + Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var q0 := base + Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var q1 := base + Vector3(cos(a1) * r1, h, sin(a1) * r1)
		var c := _vary(col, 0.1)
		_tri(st, p0, p1, q1, c)
		_tri(st, p0, q1, q0, c)


## Cone com base irregular (camada de galhos do pinheiro).
func _cone(st: SurfaceTool, base: Vector3, h: float, r: float, sides: int, col: Color, droop: float) -> void:
	var tip := base + Vector3(rng.randf_range(-0.1, 0.1), h, rng.randf_range(-0.1, 0.1))
	var ring: Array[Vector3] = []
	for i in sides:
		var a := TAU * i / sides + rng.randf_range(-0.12, 0.12)
		var rr := r * rng.randf_range(0.85, 1.12)
		ring.append(base + Vector3(cos(a) * rr, -droop * rng.randf_range(0.6, 1.2), sin(a) * rr))
	for i in sides:
		var a := ring[i]
		var b := ring[(i + 1) % sides]
		_tri(st, a, b, tip, _vary(col))
		_tri(st, base + Vector3(0, -droop * 0.3, 0), b, a, col.darkened(0.35))


## Bolha irregular (icosfera achatada com ruido): copa, arbusto, pedra.
func _blob(st: SurfaceTool, center: Vector3, size: Vector3, subdiv: int, col: Color, bumpy: float,
		bottom_dark: float = 0.3) -> void:
	var verts := _icosphere(subdiv)
	var off := Vector3(rng.randf() * 50.0, rng.randf() * 50.0, rng.randf() * 50.0)
	var moved: Array[Vector3] = []
	for v in verts.v:
		var n := noise.get_noise_3dv(v * 1.3 + off)
		moved.append(center + v * size * (1.0 + n * bumpy))
	for f in verts.f:
		var a := moved[f.x]
		var b := moved[f.y]
		var c := moved[f.z]
		var up := ((a + b + c) / 3.0 - center).normalized().y
		var shade := lerpf(1.0 - bottom_dark, 1.0, up * 0.5 + 0.5)
		var cc := _vary(col)
		_tri(st, a, b, c, Color(cc.r * shade, cc.g * shade, cc.b * shade))


func _icosphere(subdiv: int) -> Dictionary:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = []
	for p in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		v.append(p.normalized())
	var f: Array[Vector3i] = [Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10),
		Vector3i(0, 10, 11), Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6),
		Vector3i(7, 1, 8), Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8),
		Vector3i(3, 8, 9), Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7),
		Vector3i(9, 8, 1)]
	for s in subdiv:
		var cache := {}
		var nf: Array[Vector3i] = []
		for tri in f:
			var a := _mid(v, cache, tri.x, tri.y)
			var b := _mid(v, cache, tri.y, tri.z)
			var c := _mid(v, cache, tri.z, tri.x)
			nf.append_array([Vector3i(tri.x, a, c), Vector3i(tri.y, b, a), Vector3i(tri.z, c, b), Vector3i(a, b, c)])
		f = nf
	return {"v": v, "f": f}


func _mid(v: Array[Vector3], cache: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if cache.has(key):
		return cache[key]
	v.append(((v[a] + v[b]) * 0.5).normalized())
	cache[key] = v.size() - 1
	return v.size() - 1


# --- Modelos ---

func _pine(near: bool) -> SurfaceTool:
	rng.seed = 11
	var st := _begin(mat)
	var bark := Color(0.30, 0.20, 0.13)
	var green := Color(0.14, 0.30, 0.17)
	_trunk(st, Vector3.ZERO, 3.2, 0.32, 0.2, 7 if near else 4, bark)
	var layers := 5 if near else 3
	var sides := 9 if near else 6
	for i in layers:
		var t := float(i) / layers
		var y := 2.0 + t * 7.5
		var r := lerpf(2.6, 0.9, t)
		var h := lerpf(3.6, 2.6, t)
		_cone(st, Vector3(0, y, 0), h, r, sides, green.lightened(t * 0.18), 0.5 if near else 0.3)
	return st


func _broadleaf(near: bool) -> SurfaceTool:
	rng.seed = 23
	var st := _begin(mat)
	var bark := Color(0.33, 0.25, 0.18)
	var green := Color(0.27, 0.42, 0.18)
	_trunk(st, Vector3.ZERO, 4.2, 0.38, 0.24, 7 if near else 4, bark)
	if near:
		_trunk(st, Vector3(0, 3.6, 0), 2.0, 0.18, 0.08, 5, bark)
		_blob(st, Vector3(0, 6.4, 0), Vector3(2.9, 2.2, 2.9), 1, green, 0.25)
		_blob(st, Vector3(1.6, 5.6, 0.7), Vector3(1.8, 1.5, 1.8), 1, green.lightened(0.06), 0.3)
		_blob(st, Vector3(-1.4, 5.8, -0.9), Vector3(1.9, 1.6, 1.9), 1, green.darkened(0.05), 0.3)
		_blob(st, Vector3(0.3, 7.6, -0.4), Vector3(1.7, 1.3, 1.7), 1, green.lightened(0.1), 0.3)
	else:
		_blob(st, Vector3(0, 6.3, 0), Vector3(3.3, 2.5, 3.3), 0, green, 0.15)
	return st


## Silhuetas minimas para alem de ~700 m: so a copa.
func _pine_distant() -> SurfaceTool:
	rng.seed = 12
	var st := _begin(mat)
	_cone(st, Vector3(0, 1.5, 0), 9.5, 2.4, 4, Color(0.16, 0.31, 0.18), 0.0)
	return st


func _broadleaf_distant() -> SurfaceTool:
	rng.seed = 24
	var st := _begin(mat)
	var g := Color(0.27, 0.42, 0.18)
	var c := Vector3(0, 6.3, 0)
	var pts := [c + Vector3(0, 2.6, 0), c + Vector3(3.3, 0, 0), c + Vector3(0, 0, 3.3), c + Vector3(-3.3, 0, 0),
		c + Vector3(0, 0, -3.3), c + Vector3(0, -3.2, 0)]
	for i in 4:
		var a: Vector3 = pts[1 + i]
		var b: Vector3 = pts[1 + (i + 1) % 4]
		_tri(st, a, b, pts[0], g)
		_tri(st, b, a, pts[5], g.darkened(0.3))
	return st


func _rock(near: bool) -> SurfaceTool:
	rng.seed = 31
	var st := _begin(mat)
	_blob(st, Vector3(0, 0.25, 0), Vector3(0.9, 0.6, 0.75), 1 if near else 0, Color(0.50, 0.49, 0.46), 0.45, 0.45)
	return st


func _bush(near: bool) -> SurfaceTool:
	rng.seed = 41
	var st := _begin(mat)
	var green := Color(0.25, 0.40, 0.17)
	if near:
		_blob(st, Vector3(0, 0.55, 0), Vector3(0.8, 0.6, 0.8), 1, green, 0.35)
		_blob(st, Vector3(0.5, 0.4, 0.3), Vector3(0.55, 0.45, 0.55), 0, green.lightened(0.08), 0.3)
		_blob(st, Vector3(-0.45, 0.42, -0.2), Vector3(0.6, 0.45, 0.6), 0, green.darkened(0.06), 0.3)
	else:
		_blob(st, Vector3(0, 0.5, 0), Vector3(0.95, 0.65, 0.95), 0, green, 0.2)
	return st


func _stump(near: bool) -> SurfaceTool:
	rng.seed = 51
	var st := _begin(mat)
	var sides := 8 if near else 5
	_trunk(st, Vector3(0, -0.1, 0), 0.7, 0.42, 0.36, sides, Color(0.30, 0.21, 0.14))
	# Tampa clara (madeira cortada).
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		_tri(st, Vector3(0, 0.6, 0), Vector3(cos(a1) * 0.36, 0.6, sin(a1) * 0.36),
			Vector3(cos(a0) * 0.36, 0.6, sin(a0) * 0.36), Color(0.72, 0.58, 0.38))
	return st


func _branch(near: bool) -> SurfaceTool:
	rng.seed = 61
	var st := _begin(mat)
	var bark := Color(0.36, 0.27, 0.19)
	var sides := 5 if near else 3
	# Galho deitado no chao: dois trechos tortos ao longo de x.
	_log(st, Vector3(-0.8, 0.07, 0), Vector3(0.1, 0.1, 0.12), 0.07, sides, bark)
	_log(st, Vector3(0.1, 0.1, 0.12), Vector3(0.85, 0.06, -0.05), 0.05, sides, bark)
	if near:
		_log(st, Vector3(0.0, 0.09, 0.08), Vector3(0.35, 0.12, 0.45), 0.03, 3, bark)
	return st


func _log(st: SurfaceTool, a: Vector3, b: Vector3, r: float, sides: int, col: Color) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var up := side.cross(dir).normalized()
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var o0 := (side * cos(a0) + up * sin(a0)) * r
		var o1 := (side * cos(a1) + up * sin(a1)) * r
		var c := _vary(col, 0.1)
		_tri(st, a + o0, a + o1, b + o1, c)
		_tri(st, a + o0, b + o1, b + o0, c)


func _reeds(near: bool) -> SurfaceTool:
	rng.seed = 71
	var st := _begin(mat_double)
	var count := 9 if near else 4
	for i in count:
		var base := Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45))
		var h := rng.randf_range(1.0, 1.8)
		var lean := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		var w := 0.06
		var ang := rng.randf() * PI
		var s := Vector3(cos(ang), 0, sin(ang)) * w
		var col := Color(0.42, 0.50, 0.24).lerp(Color(0.62, 0.58, 0.33), rng.randf())
		_tri(st, base - s, base + s, base + Vector3(0, h, 0) + lean, col)
	return st

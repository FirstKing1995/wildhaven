extends SceneTree
## Converte modelos glTF do pacote CC0 (assets/terceiros/quaternius_nature) nas malhas do jogo.
## Para cada tipo: malha perto (completa), longe (~20% dos triangulos) e distante (a mais simples),
## materiais trocados pelo shader de folhagem (folhas, grama, flores) ou casca/pedra estilizada.
## Tambem grava os .tres em data/world/ (variantes ganham type_id proprio).
##
## Rodar COM janela (precisa da placa de video para fotografar os impostores):
##   Godot --path . --script res://tools/importar_pacote.gd
## (antes, rodar --import uma vez para o Godot conhecer os .gltf)
## Arvores: de longe viram "impostor" = foto da arvore em dois planos cruzados (4 triangulos).

const SRC := "res://assets/terceiros/quaternius_nature/"
const OUT := "res://data/world/modelos/pacote/"
const DATA := "res://data/world/"
const FOLHAGEM := preload("res://shaders/folhagem.gdshader")

## arquivo .tres -> [modelo glTF, type_id, base (.tres que da as regras), altura alvo (m, 0 = original)]
const ITENS := [
	["arvore_pinheiro.tres", "Pine_1", 0, "", 13.0],
	["arvore_pinheiro_2.tres", "Pine_2", 7, "arvore_pinheiro.tres", 12.0],
	["arvore_pinheiro_3.tres", "Pine_3", 8, "arvore_pinheiro.tres", 12.5],
	["arvore_pinheiro_4.tres", "Pine_4", 9, "arvore_pinheiro.tres", 15.0],
	["arvore_folhosa.tres", "CommonTree_1", 4, "", 10.0],
	["arvore_folhosa_2.tres", "CommonTree_2", 10, "arvore_folhosa.tres", 10.5],
	["arvore_folhosa_3.tres", "CommonTree_3", 11, "arvore_folhosa.tres", 12.0],
	["arvore_folhosa_4.tres", "CommonTree_4", 12, "arvore_folhosa.tres", 12.0],
	["pedra.tres", "Rock_Medium_1", 1, "", 0.0],
	["pedra_2.tres", "Rock_Medium_2", 13, "pedra.tres", 0.0],
	["pedra_3.tres", "Rock_Medium_3", 14, "pedra.tres", 0.0],
	["arbusto.tres", "Bush_Common", 2, "", 1.4],
	["arbusto_flores.tres", "Bush_Common_Flowers", 15, "arbusto.tres", 1.4],
	["samambaia.tres", "Fern_1", 16, "arbusto.tres", 0.0],
]

## Materiais do pacote que viram folhagem (com vento e recorte).
const FOLHAS := ["Leaves", "Grass", "Flowers"]

var _tex_cache := {}


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for item: Array in ITENS:
		await _importar(item[0], item[1], item[2], item[3], item[4])
	print("importar_pacote: ok")
	quit()


func _importar(tres_name: String, model: String, type_id: int, base: String, target_h: float) -> void:
	var scene: PackedScene = load(SRC + model + ".gltf")
	var root := scene.instantiate()
	# Junta as superficies de todos os MeshInstance3D, agrupadas por material.
	var groups := {}   # nome do material -> {mat, verts, normals, uvs, idx}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var xf := _xform_to_root(mi, root)
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var mat := mi.get_active_material(s)
			var key := mat.resource_name if mat else "sem"
			if not groups.has(key):
				groups[key] = {"mat": mat, "v": PackedVector3Array(), "n": PackedVector3Array(),
					"uv": PackedVector2Array(), "i": PackedInt32Array()}
			var g: Dictionary = groups[key]
			var base_i: int = g.v.size()
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var uvs = arr[Mesh.ARRAY_TEX_UV]
			for k in verts.size():
				g.v.append(xf * verts[k])
				g.n.append((xf.basis * norms[k]).normalized())
				g.uv.append(uvs[k] if uvs != null else Vector2.ZERO)
			var idx = arr[Mesh.ARRAY_INDEX]
			if idx == null or idx.size() == 0:
				for k in verts.size():
					g.i.append(base_i + k)
			else:
				for k in idx.size():
					g.i.append(base_i + idx[k])
	root.free()

	# Escala para a altura alvo e assenta a base no chao (afunda 10 cm para nao flutuar).
	var aabb := AABB()
	var first := true
	for g: Dictionary in groups.values():
		for v in g.v:
			if first:
				aabb = AABB(v, Vector3.ZERO)
				first = false
			else:
				aabb = aabb.expand(v)
	var sc := 1.0 if target_h <= 0.0 else target_h / aabb.size.y
	var center := aabb.get_center()
	var shift := Vector3(-center.x, -aabb.position.y, -center.z)
	var height := aabb.size.y * sc

	var im := ImporterMesh.new()
	for key: String in groups:
		var g: Dictionary = groups[key]
		for k in g.v.size():
			g.v[k] = (g.v[k] + shift) * sc
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		arrays[Mesh.ARRAY_NORMAL] = g.n
		arrays[Mesh.ARRAY_TEX_UV] = g.uv
		arrays[Mesh.ARRAY_INDEX] = g.i
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, _material(key, g.mat, height), key)
	im.generate_lods(25.0, 60.0, [])

	var name := tres_name.trim_suffix(".tres")
	var near := _mesh_from_lod(im, -1)
	var far := _mesh_from_lod(im, 0.2)
	var distant := _mesh_from_lod(im, 0.05)
	if height > 6.0:
		far = await _impostor(near, height)
		distant = far
	ResourceSaver.save(near, OUT + name + "_perto.res")
	ResourceSaver.save(far, OUT + name + "_longe.res")
	ResourceSaver.save(distant, OUT + name + "_distante.res")

	var t: WorldObjectType
	if base == "":
		t = load(DATA + tres_name)
	else:
		t = (load(DATA + base) as WorldObjectType).duplicate()
		t.type_id = type_id
	t.mesh_near = load(OUT + name + "_perto.res")
	t.mesh_far = load(OUT + name + "_longe.res")
	t.mesh_offset_y = 0.0
	if t.visible_distant:
		t.mesh_distant = load(OUT + name + "_distante.res")
	if height > 6.0:
		var mid := _mesh_from_lod(im, 0.18)
		ResourceSaver.save(mid, OUT + name + "_medio.res")
		t.mesh_mid = load(OUT + name + "_medio.res")
		t.near_end = 45.0
		t.mid_end = 130.0
		t.cast_shadows_mid = true
		t.far_end = 1000.0
		t.distant_keep = 0.8
	if model == "Fern_1":
		t.display_name = "Samambaia"
		t.has_collision = false
		t.near_end = 50.0
		t.far_end = 120.0
		t.cast_shadows_near = false
	elif model == "Bush_Common_Flowers":
		t.display_name = "Arbusto florido"
	if model.begins_with("Rock"):
		t.collision_radius = aabb.size.x * sc * 0.38
		t.collision_height = height
	t.take_over_path(DATA + tres_name)
	ResourceSaver.save(t, DATA + tres_name)
	print("%-24s %-20s tris perto %6d longe %5d distante %4d  altura %.1f m" % [
		tres_name, model, _tris(near), _tris(far), _tris(distant), height])


## Fotografa a arvore de frente e de lado (so a cor, luz ambiente branca) e monta dois
## planos cruzados com essas fotos. A luz do jogo cai por cima, com normais quase para cima.
func _impostor(mesh: ArrayMesh, height: float) -> ArrayMesh:
	var aabb := mesh.get_aabb()
	var size := maxf(height, maxf(aabb.size.x, aabb.size.z)) * 1.04
	var res := 512
	var vp := SubViewport.new()
	vp.size = Vector2i(res, res)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	vp.add_child(mi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = size
	cam.near = 0.1
	cam.far = size * 4.0
	vp.add_child(cam)
	root.add_child(vp)
	var atlas := Image.create(res * 2, res, false, Image.FORMAT_RGBA8)
	for view in 2:
		var dir := Vector3(0, 0, 1) if view == 0 else Vector3(1, 0, 0)
		cam.look_at_from_position(Vector3(0, size * 0.5, 0) + dir * size * 2.0, Vector3(0, size * 0.5, 0), Vector3.UP)
		for k in 4:
			await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(img, Rect2i(0, 0, res, res), Vector2i(view * res, 0))
	vp.queue_free()
	_fix_alpha_edges(atlas)
	atlas.generate_mipmaps()
	var tex := ImageTexture.create_from_image(atlas)
	var mat := ShaderMaterial.new()
	mat.shader = FOLHAGEM
	mat.set_shader_parameter("albedo_tex", tex)
	mat.set_shader_parameter("height", size)
	mat.set_shader_parameter("alpha_cut", 0.5)
	mat.set_shader_parameter("wind_strength", 0.08)
	mat.set_shader_parameter("flutter", 0.0)
	mat.set_shader_parameter("tint_bottom", Color(0.9, 0.95, 0.95))
	mat.set_shader_parameter("tint_top", Color(1.0, 1.0, 0.95))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := size * 0.5
	for view in 2:
		var right := Vector3(1, 0, 0) if view == 0 else Vector3(0, 0, -1)
		var fwd := right.cross(Vector3.UP)
		var nrm := (Vector3.UP * 0.8 + fwd * 0.2).normalized()
		var u0 := view * 0.5
		var u1 := u0 + 0.5
		var c := [-right * h, right * h, right * h + Vector3.UP * size, -right * h + Vector3.UP * size]
		var uv := [Vector2(u0, 1), Vector2(u1, 1), Vector2(u1, 0), Vector2(u0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm)
			st.set_uv(uv[k])
			st.add_vertex(c[k])
	var out := st.commit()
	out.surface_set_material(0, mat)
	return out


## Pixels transparentes herdam a cor do vizinho visivel (evita borda escura nos mipmaps).
func _fix_alpha_edges(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for pass_i in 4:
		var src: Image = img.duplicate()
		for y in h:
			for x in w:
				var me: Color = src.get_pixel(x, y)
				if me.a > 0.05 or me.r + me.g + me.b > 0.0:
					continue
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q: Vector2i = Vector2i(x, y) + d
					if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h:
						continue
					var c: Color = src.get_pixel(q.x, q.y)
					if c.a > 0.05 or c.r + c.g + c.b > 0.0:
						img.set_pixel(x, y, Color(c.r, c.g, c.b, 0.0))
						break


## Malha com os indices do nivel de detalhe que fica perto de 'ratio' dos triangulos originais.
## ratio < 0 = malha completa.
func _mesh_from_lod(im: ImporterMesh, ratio: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for s in im.get_surface_count():
		var arrays := im.get_surface_arrays(s)
		if ratio > 0.0:
			var full: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
			var best: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for l in im.get_surface_lod_count(s):
				var li := im.get_surface_lod_indices(s, l)
				best = li
				if li.size() <= full * ratio:
					break
			arrays[Mesh.ARRAY_INDEX] = best
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, im.get_surface_material(s))
		mesh.surface_set_name(mesh.get_surface_count() - 1, im.get_surface_name(s))
	return mesh


func _material(key: String, src: Material, height: float) -> Material:
	var tex: Texture2D = null
	var normal: Texture2D = null
	if src is BaseMaterial3D:
		tex = src.albedo_texture
		normal = src.normal_texture
	var is_leaf := false
	for f: String in FOLHAS:
		if key.begins_with(f):
			is_leaf = true
	# O arbusto do pacote usa folhas vermelhas de outono; aqui ele fica verde.
	if key == "Leaves_TwistedTree":
		tex = load(SRC + "Leaves_NormalTree_C.png")
	if is_leaf and tex != null:
		var m := ShaderMaterial.new()
		m.shader = FOLHAGEM
		m.set_shader_parameter("albedo_tex", tex)
		m.set_shader_parameter("height", maxf(height, 0.5))
		if key.begins_with("Grass") or key.begins_with("Flowers") or height < 3.0:
			m.set_shader_parameter("wind_strength", 0.06)
			m.set_shader_parameter("flutter", 0.02)
		if key.begins_with("Leaves_Pine"):
			m.set_shader_parameter("tint_bottom", Color(0.5, 0.64, 0.6))
			m.set_shader_parameter("tint_top", Color(0.95, 1.0, 0.82))
			m.set_shader_parameter("wind_strength", 0.08)
		return m
	var std := StandardMaterial3D.new()
	std.albedo_texture = tex
	if tex == null and src is BaseMaterial3D:
		std.albedo_color = src.albedo_color
	if normal != null:
		std.normal_enabled = true
		std.normal_texture = normal
		std.normal_scale = 0.6
	std.roughness = 0.92
	std.metallic_specular = 0.25
	std.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return std


func _xform_to_root(n: Node3D, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	if root is Node3D:
		xf = (root as Node3D).transform * xf
	return xf


func _tris(m: Mesh) -> int:
	var t := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		t += (idx.size() if idx != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t

extends SceneTree
## Converte os enfeites miudos do pacote CC0 (trevos, pedrinhas, cogumelos) em malhas
## unicas para o GrassField espalhar junto com a grama. Nao sao objetos do mundo: nao entram
## no save, nao tem colisao e somem perto de onde a grama some.
## Rodar (sem janela): Godot --headless --path . --script res://tools/importar_detalhes.gd

const SRC := "res://assets/terceiros/quaternius_nature/"
const OUT := "res://data/world/modelos/detalhes/"
const FOLHAGEM := preload("res://shaders/folhagem.gdshader")

## arquivo -> [modelo glTF, altura alvo em metros (0 = original)]
const ITENS := [
	["trevo", "Clover_1", 0.14],
	["pedrinha_1", "Pebble_Round_1", 0.0],
	["pedrinha_2", "Pebble_Round_3", 0.0],
	["cogumelo", "Mushroom_Common", 0.22],
]
const FOLHAS := ["Leaves", "Grass", "Flowers", "Clover"]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for item: Array in ITENS:
		_importar(item[0], item[1], item[2])
	print("importar_detalhes: ok")
	quit()


func _importar(out_name: String, model: String, target_h: float) -> void:
	var scene: PackedScene = load(SRC + model + ".gltf")
	var root := scene.instantiate()
	var groups := {}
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
	var aabb := AABB()
	var first := true
	for g: Dictionary in groups.values():
		for v in g.v:
			aabb = AABB(v, Vector3.ZERO) if first else aabb.expand(v)
			first = false
	var sc := 1.0 if target_h <= 0.0 else target_h / maxf(aabb.size.y, 0.001)
	var c := aabb.get_center()
	var shift := Vector3(-c.x, -aabb.position.y, -c.z)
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
	# Versao simplificada: estes enfeites aparecem as centenas por ladrilho.
	im.generate_lods(25.0, 60.0, [])
	var mesh := ArrayMesh.new()
	var tris := 0
	for s in im.get_surface_count():
		var arrays := im.get_surface_arrays(s)
		var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var best := full
		for l in im.get_surface_lod_count(s):
			best = im.get_surface_lod_indices(s, l)
			if best.size() <= maxi(int(full.size() * 0.3), 3 * 60):
				break
		arrays[Mesh.ARRAY_INDEX] = best
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(s, im.get_surface_material(s))
		tris += best.size() / 3
	ResourceSaver.save(mesh, OUT + out_name + ".res")
	print("%-14s %-18s tris %5d  altura %.2f m" % [out_name, model, tris, height])


func _material(key: String, src: Material, height: float) -> Material:
	var tex: Texture2D = src.albedo_texture if src is BaseMaterial3D else null
	var is_leaf := false
	for f: String in FOLHAS:
		if key.begins_with(f):
			is_leaf = true
	if is_leaf and tex != null:
		var m := ShaderMaterial.new()
		m.shader = FOLHAGEM
		m.set_shader_parameter("albedo_tex", tex)
		m.set_shader_parameter("height", maxf(height, 0.1))
		m.set_shader_parameter("wind_strength", 0.05)
		m.set_shader_parameter("flutter", 0.015)
		m.set_shader_parameter("tint_bottom", Color(0.8, 0.88, 0.8))
		m.set_shader_parameter("tint_top", Color(1.05, 1.05, 0.95))
		return m
	var std := StandardMaterial3D.new()
	std.albedo_texture = tex
	if src is BaseMaterial3D:
		std.albedo_color = src.albedo_color
	std.roughness = 0.9
	std.metallic_specular = 0.25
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

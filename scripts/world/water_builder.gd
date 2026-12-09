class_name WaterBuilder
extends Node3D
## Superficie da agua (lagos e rios) a partir de res://world/mapa/mapa.json.
## So visual por enquanto: nadar entra numa fase futura. O leito ja vem escavado no terreno.

const LAKE_SEGMENTS := 96
const LAKE_MARGIN := 4.0      # a agua passa um pouco da margem e some sob a praia
const RIVER_MARGIN := 2.5

var lake_material: StandardMaterial3D
var river_material: StandardMaterial3D


func build(map: Dictionary) -> void:
	lake_material = _material(Color(0.16, 0.30, 0.36, 0.78))
	river_material = _material(Color(0.20, 0.34, 0.38, 0.7))
	for lake in map.get("lagos", []):
		_add(_lake_mesh(lake), lake_material, "Lago_" + lake.id)
	for river in map.get("rios", []):
		_add(_river_mesh(river), river_material, "Rio_" + river.id)


func _material(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic = 0.1
	m.metallic_specular = 0.7
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _add(mesh: Mesh, mat: Material, node_name: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _lake_mesh(lake: Dictionary) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var c := Vector3(lake.x, lake.nivel, lake.z)
	var shape := {"r": lake.r, "a": lake.a, "b": lake.b}
	for i in LAKE_SEGMENTS:
		var a0 := TAU * i / LAKE_SEGMENTS
		var a1 := TAU * (i + 1) / LAKE_SEGMENTS
		var r0 := MasterMap.lake_radius(shape, a0) + LAKE_MARGIN
		var r1 := MasterMap.lake_radius(shape, a1) + LAKE_MARGIN
		st.add_vertex(c)
		st.add_vertex(c + Vector3(cos(a1) * r1, 0, sin(a1) * r1))
		st.add_vertex(c + Vector3(cos(a0) * r0, 0, sin(a0) * r0))
	return st.commit()


## Faixa que segue o rio, com a altura da agua de cada ponto (cachoeiras incluidas).
func _river_mesh(river: Dictionary) -> ArrayMesh:
	var pts: Array = river.pontos
	var half: float = river.w + RIVER_MARGIN
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	for k in pts.size():
		var a: Array = pts[maxi(k - 1, 0)]
		var b: Array = pts[mini(k + 1, pts.size() - 1)]
		var dir := Vector2(b[0] - a[0], b[1] - a[1]).normalized()
		var side := Vector3(-dir.y, 0, dir.x) * half
		var p := Vector3(pts[k][0], pts[k][2], pts[k][1])
		left.append(p - side)
		right.append(p + side)
	for k in pts.size() - 1:
		for v in [left[k], right[k], right[k + 1], left[k], right[k + 1], left[k + 1]]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

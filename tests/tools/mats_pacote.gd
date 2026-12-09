extends SceneTree
func _initialize():
	for f in ["Pine_1", "CommonTree_1", "Bush_Common", "Bush_Common_Flowers", "Fern_1", "Rock_Medium_1"]:
		var root: Node = (load("res://assets/terceiros/quaternius_nature/%s.gltf" % f) as PackedScene).instantiate()
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var m = mi.get_active_material(s)
				var arr := mi.mesh.surface_get_arrays(s)
				var c = arr[Mesh.ARRAY_COLOR]
				var avg := Color(0,0,0,0)
				if c != null:
					for col in c: avg += col
					avg /= c.size()
				print(f, " ", m.resource_name, " tex=", m.albedo_texture.resource_path if m.albedo_texture else "-", " cor=", m.albedo_color, " vcolor=", m.vertex_color_use_as_albedo, " media_vc=", avg)
		root.free()
	quit()

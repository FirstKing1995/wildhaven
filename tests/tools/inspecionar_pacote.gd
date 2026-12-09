extends SceneTree
func _initialize():
	var dir := "res://assets/terceiros/quaternius_nature/"
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gltf"):
			continue
		var scene: PackedScene = load(dir + f)
		var root := scene.instantiate()
		var tris := 0
		var aabb := AABB()
		var first := true
		var mats := []
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = mi.mesh
			for s in m.get_surface_count():
				var arr := m.surface_get_arrays(s)
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				tris += (idx.size() if idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
				var mat := m.surface_get_material(s)
				mats.append(mat.resource_name if mat else "-")
			var box: AABB = mi.global_transform * m.get_aabb() if mi.is_inside_tree() else mi.transform * m.get_aabb()
			aabb = box if first else aabb.merge(box)
			first = false
		print("%-30s tris %6d  tam %s  mats %s" % [f, tris, aabb.size.snapped(Vector3(0.01,0.01,0.01)), mats])
		root.free()
	quit()

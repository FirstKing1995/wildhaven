extends SceneTree
## Ferramenta de conferencia: desenha flores do GrassField na frente da camera e salva uma foto.
func _initialize() -> void:
	var root3d := Node3D.new()
	root.add_child(root3d)
	var cam := Camera3D.new()
	root3d.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.0, 2.0), Vector3(0, 0.3, 0), Vector3.UP)
	var sun := DirectionalLight3D.new()
	root3d.add_child(sun)
	sun.rotation_degrees = Vector3(-40, 30, 0)
	print("inicio")
	var mesh: ArrayMesh = load("res://scripts/world/flower_mesh.gd").build()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/flor.gdshader")
	RenderingServer.global_shader_parameter_add(&"wh_wind", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 0, 1, 1))
	RenderingServer.global_shader_parameter_add(&"wh_player_pos", RenderingServer.GLOBAL_VAR_TYPE_VEC3, Vector3(0, -1000, 0))
	mat.set_shader_parameter("fade_end", 50.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 9
	for i in 9:
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3((i % 3 - 1) * 0.6, 0, (i / 3 - 1) * 0.6)))
		mm.set_instance_custom_data(i, Color(1, 1, 1))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	root3d.add_child(mmi)
	var plain := MeshInstance3D.new()
	plain.mesh = mesh
	plain.position = Vector3(1.2, 0, 0)
	root3d.add_child(plain)
	print("tris ", mesh.get_faces().size() / 3, " aabb ", mesh.get_aabb())
	for k in 10:
		await process_frame
	print("foto")
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()

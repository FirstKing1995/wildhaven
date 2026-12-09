extends SceneTree
func _initialize():
	var args := OS.get_cmdline_user_args()
	var t := Terrain3D.new()
	t.data_directory = "res://world/terrain/data"
	if "rs" in args: t.region_size = 512
	if "vs" in args: t.vertex_spacing = 2.0
	root.add_child(t)
	await process_frame
	if "look" in args:
		await TerrainLook.apply(t)
	if "col" in args:
		var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(2560, 60, 4500)
		t.clipmap_target = cam; t.collision_target = cam
	for i in 5: await process_frame
	print("OK regions=", t.data.get_region_count(), " h=", t.data.get_height(Vector3(2561,0,4521)))
	quit()

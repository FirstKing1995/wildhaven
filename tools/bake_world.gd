extends SceneTree
## World Baker da Fase 0.
## Gera o terreno de teste (Terrain3D) e os dados base das celulas.
##
## Uso (pasta do projeto):
##   Godot_console.exe --headless --path . --script res://tools/bake_world.gd -- --area=proto
##   Godot_console.exe --headless --path . --script res://tools/bake_world.gd -- --area=full
##
## proto: 2 x 2 regioes (2048 m) em world/terrain/data + 64 celulas em world/cells
## full : 5 x 5 regioes (5120 m) em world/terrain/data_full, so terreno (teste de memoria)
##
## E deterministico: mesma semente = mesmo mundo. Mudar o algoritmo depois de haver
## saves exige migracao (ver docs/ARCHITECTURE.md, ids estaveis).

const SEED := 1995
const PROTO_DIR := "res://world/terrain/data"
const FULL_DIR := "res://world/terrain/data_full"

const TREE := 0
const ROCK := 1
const BUSH := 2

var _fbm := FastNoiseLite.new()
var _macro := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _biome := FastNoiseLite.new()


func _initialize() -> void:
	_setup_noise()
	_run.call_deferred()


func _run() -> void:
	var area := "proto"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--area="):
			area = arg.get_slice("=", 1)
	var t0 := Time.get_ticks_msec()
	if area == "full":
		await _bake_terrain(5, FULL_DIR, 2)
	else:
		var terrain := await _bake_terrain(2, PROTO_DIR, 1)
		_bake_cells(terrain, 8)
	print("Baker terminou em %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit()


func _setup_noise() -> void:
	_fbm.seed = SEED
	_fbm.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_fbm.frequency = 0.0015
	_fbm.fractal_type = FastNoiseLite.FRACTAL_FBM
	_fbm.fractal_octaves = 5

	_macro.seed = SEED + 1
	_macro.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_macro.frequency = 0.0006
	_macro.fractal_octaves = 2

	_ridge.seed = SEED + 2
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.frequency = 0.0012
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 4

	_biome.seed = SEED + 3
	_biome.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_biome.frequency = 0.0025
	_biome.fractal_octaves = 2


## Altura em metros num ponto do mundo.
func height_at(x: float, z: float) -> float:
	var hills := _fbm.get_noise_2d(x, z)
	var mask := smoothstep(-0.1, 0.5, _macro.get_noise_2d(x, z))
	var ridge := _ridge.get_noise_2d(x, z) * 0.5 + 0.5
	return 30.0 + hills * 25.0 + mask * ridge * ridge * 230.0


func _bake_terrain(regions_per_side: int, dir: String, step: int) -> Terrain3D:
	var size_m := int(WorldGrid.REGION_SIZE) * regions_per_side
	var px := size_m / step
	print("Gerando relevo %d x %d m (amostra a cada %d m)..." % [size_m, size_m, step])
	var img := Image.create_empty(px, px, false, Image.FORMAT_RF)
	for y in px:
		for x in px:
			img.set_pixel(x, y, Color(height_at(x * step, y * step), 0.0, 0.0, 1.0))
	if step > 1:
		img.resize(size_m, size_m, Image.INTERPOLATE_CUBIC)

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("terrain3d") and f.ends_with(".res"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(f)))

	var terrain := Terrain3D.new()
	root.add_child(terrain)
	await process_frame
	# region_size so vale depois que o no entra na arvore (descoberto em 06/12).
	terrain.change_region_size(Terrain3D.SIZE_1024)
	await process_frame
	terrain.data.import_images([img, null, null], Vector3.ZERO, 0.0, 1.0)
	terrain.data.save_directory(dir)
	print("Terreno salvo em %s (%d regioes)" % [dir, terrain.data.get_region_count()])
	return terrain


func _bake_cells(terrain: Terrain3D, cells_per_side: int) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WorldGrid.CELLS_DIR))
	var total := 0
	for cy in cells_per_side:
		for cx in cells_per_side:
			var cell := Vector2i(cx, cy)
			var data := _bake_cell(terrain, cell)
			total += data.count()
			var err := ResourceSaver.save(data, WorldGrid.cell_file(cell), ResourceSaver.FLAG_COMPRESS)
			if err != OK:
				push_error("Falha ao salvar celula %s: %s" % [cell, error_string(err)])
	print("%d celulas, %d objetos" % [cells_per_side * cells_per_side, total])


func _bake_cell(terrain: Terrain3D, cell: Vector2i) -> CellData:
	var data := CellData.new()
	data.cell = cell
	data.generator_seed = SEED
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([SEED, cell.x, cell.y])
	var origin := WorldGrid.cell_origin(cell)
	# Ordem fixa: arvores, pedras, arbustos. Nunca mudar sem migracao.
	_scatter(terrain, data, rng, origin, TREE, 7.0, 0.32, 0.03)
	_scatter(terrain, data, rng, origin, ROCK, 16.0, 0.30, 0.22)
	_scatter(terrain, data, rng, origin, BUSH, 10.0, 0.05, 0.16)
	return data


## Grade com sorteio: cada casa de 'step' metros recebe no maximo 1 objeto.
func _scatter(terrain: Terrain3D, data: CellData, rng: RandomNumberGenerator, origin: Vector3,
		type_id: int, step: float, p_forest: float, p_field: float) -> void:
	var n := int(WorldGrid.CELL_SIZE / step)
	for gz in n:
		for gx in n:
			var x := origin.x + (gx + rng.randf_range(0.1, 0.9)) * step
			var z := origin.z + (gz + rng.randf_range(0.1, 0.9)) * step
			var roll := rng.randf()
			var yaw := rng.randf() * TAU
			var scale := rng.randf_range(0.75, 1.3)
			var forest := _biome.get_noise_2d(x, z) > -0.15
			if roll > (p_forest if forest else p_field):
				continue
			var h := terrain.data.get_height(Vector3(x, 0.0, z))
			if is_nan(h):
				continue
			if type_id == TREE:
				if h > 210.0 or _slope(terrain, x, z) > 0.7:
					continue
			data.add(type_id, Vector3(x, h, z), yaw, scale)


func _slope(terrain: Terrain3D, x: float, z: float) -> float:
	var hx := terrain.data.get_height(Vector3(x + 1.0, 0.0, z)) - terrain.data.get_height(Vector3(x - 1.0, 0.0, z))
	var hz := terrain.data.get_height(Vector3(x, 0.0, z + 1.0)) - terrain.data.get_height(Vector3(x, 0.0, z - 1.0))
	return Vector2(hx, hz).length() * 0.5

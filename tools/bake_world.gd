extends SceneTree
## World Baker da Fase 2: transforma o mapa-mestre (scripts/world_gen/master_map.gd)
## no mundo de 5 x 5 km.
##
## Uso (pasta do projeto):
##   Godot_console.exe --headless --path . --script res://tools/bake_world.gd
##
## Grava:
##   world/terrain/data/      terreno Terrain3D: 25 regioes de 1024 m, um ponto a cada 2 m
##   world/cells/c_XX_YY.res  objetos base das 400 celulas
##   world/mapa/mapa.json     lagos, rios, trilhas, pontos de interesse, inicio (lido pelo jogo)
##   docs/img/mapa_mestre.png figura do mapa para conferir
##
## E deterministico. Mudar o algoritmo depois de haver saves de jogadores exige migracao
## (ids estaveis, ver docs/ARCHITECTURE.md).

const TERRAIN_DIR := "res://world/terrain/data"
const SPACING := 2.0
const PX := 2560                  # pontos por lado (5120 m / 2 m)
const BANK := 24.0                # largura da margem que desce ate o rio (m)
const SHORE := 70.0               # largura da praia dos lagos (m)
const FAR := 1.0e9

const PINE := 0
const ROCK := 1
const BUSH := 2
const STUMP := 3
const BROADLEAF := 4
const BRANCH := 5
const REED := 6
const FERN := 16
## Variantes de cada tipo (modelos diferentes do pacote CC0). Escolhidas pela posicao,
## sem gastar sorteio, para nao mudar o resto do mundo.
const VARIANTS := {
	PINE: [0, 7, 8, 9],
	BROADLEAF: [4, 10, 11, 12],
	ROCK: [1, 13, 14],
	BUSH: [2, 2, 15],
}

var mm := MasterMap.new()
var h0 := PackedFloat32Array()        # relevo grosso 512 x 512
var biome := PackedByteArray()        # bioma por pixel grosso
var hf := PackedFloat32Array()        # altura final 2560 x 2560
var river_d := PackedFloat32Array()   # distancia ao rio mais proximo
var river_wl := PackedFloat32Array()  # nivel da agua desse rio
var river_w := PackedFloat32Array()   # meia largura desse rio
var lake_sd := PackedFloat32Array()   # distancia com sinal a margem do lago mais proximo
var lake_lvl := PackedFloat32Array()
var trail_d := PackedFloat32Array()
var lakes: Array = []
var rivers: Array = []
var pois: Array = []
var trails: Array = []
var color := PackedByteArray()      # cor do chao RGBA8 (membro: lambdas nao alteram locais)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	_step("relevo grosso", _coarse)
	_step("lagos", _lakes)
	_step("rios", _rivers)
	_step("pontos de interesse", _resolve_pois)
	_step("trilhas", _trails)
	_step("relevo fino", _fine_height)
	_step("aplainar pontos de interesse", _flatten_pois)
	_step("distancias de agua e trilha", _distance_fields)
	_step("rios, lagos e margens", _carve)
	_step("cores do chao", func(): color = _color_map())
	var terrain: Terrain3D = await _save_terrain(color)
	_step("alturas dos pontos de interesse", func(): _poi_heights(terrain))
	_step("objetos das 400 celulas", func(): _bake_cells(terrain))
	_step("mapa.json", _save_json)
	_step("figura do mapa", func(): _preview(color))
	print("Baker terminou em %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit()


func _step(label: String, f: Callable) -> void:
	var t := Time.get_ticks_msec()
	f.call()
	print("  %-32s %6.1f s" % [label, (Time.get_ticks_msec() - t) / 1000.0])


# --- Camada grossa ---

func _coarse() -> void:
	var n := MasterMap.COARSE_PX
	h0.resize(n * n)
	biome.resize(n * n)
	for j in n:
		for i in n:
			var x := (i + 0.5) * MasterMap.COARSE
			var z := (j + 0.5) * MasterMap.COARSE
			var h := mm.macro_height(x, z)
			h0[j * n + i] = h
			biome[j * n + i] = mm.biome_at(x, z, h)


func coarse_h(x: float, z: float) -> float:
	var n := MasterMap.COARSE_PX
	var fx := clampf(x / MasterMap.COARSE - 0.5, 0.0, n - 1.001)
	var fz := clampf(z / MasterMap.COARSE - 0.5, 0.0, n - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var a := lerpf(h0[j * n + i], h0[j * n + i + 1], tx)
	var b := lerpf(h0[(j + 1) * n + i], h0[(j + 1) * n + i + 1], tx)
	return lerpf(a, b, tz)


func coarse_biome(x: float, z: float) -> int:
	var n := MasterMap.COARSE_PX
	var i := clampi(int(x / MasterMap.COARSE), 0, n - 1)
	var j := clampi(int(z / MasterMap.COARSE), 0, n - 1)
	return biome[j * n + i]


func _lakes() -> void:
	for def in MasterMap.LAKES:
		var lake: Dictionary = def.duplicate()
		# Nivel = media do chao em volta, 2 m abaixo. A margem e suavizada depois (_carve).
		var sum := 0.0
		for k in 72:
			var ang := TAU * k / 72.0
			var r := MasterMap.lake_radius(lake, ang) * 1.12
			var p: Vector2 = lake.c + Vector2.from_angle(ang) * r
			sum += coarse_h(p.x, p.y)
		var rim := sum / 72.0
		lake["nivel"] = snappedf(rim - 2.0, 0.01)
		# Entorno nivelado: ate 260 m da margem o chao tende a altura media da borda.
		# Sem isso o lago ficava acima do chao de um lado (represa) e num buraco do outro.
		var n := MasterMap.COARSE_PX
		var reach: float = lake.r * (1.0 + lake.a + lake.b) + 260.0
		var c: Vector2 = lake.c
		for j in range(maxi(int((c.y - reach) / MasterMap.COARSE), 0), mini(int((c.y + reach) / MasterMap.COARSE) + 1, n)):
			for i in range(maxi(int((c.x - reach) / MasterMap.COARSE), 0), mini(int((c.x + reach) / MasterMap.COARSE) + 1, n)):
				var p := Vector2((i + 0.5) * MasterMap.COARSE, (j + 0.5) * MasterMap.COARSE)
				var sd := MasterMap.lake_signed_distance(lake, p)
				var t := smoothstep(0.0, 260.0, sd)
				h0[j * n + i] = lerpf(rim, h0[j * n + i], t)
		lakes.append(lake)
		print("    %s: nivel %.1f m" % [lake.nome, lake.nivel])


func _lake(id: String) -> Dictionary:
	for l in lakes:
		if l.id == id:
			return l
	return {}


## Perfil da agua: so desce, da nascente (ou lago de origem) ate o lago de destino.
func _rivers() -> void:
	for def in MasterMap.RIVERS:
		var path := mm.river_path(def)
		var end_level: float = _lake(def.para).nivel if def.has("para") else -FAR
		var level: float = _lake(def.de).nivel if def.has("de") else coarse_h(path[0].x, path[0].y) - 1.5
		var pts: Array = []
		for k in path.size():
			var p := path[k]
			level = maxf(minf(level, coarse_h(p.x, p.y) - 1.5), end_level)
			if k == path.size() - 1:
				level = end_level
			pts.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(level, 0.01)])
		# Saida de lago: a agua desce devagar (15 cm a cada 10 m) nos primeiros 400 m.
		if def.has("de"):
			pts[0][2] = _lake(def.de).nivel
			for k in range(1, mini(40, pts.size())):
				pts[k][2] = maxf(pts[k][2], pts[k - 1][2] - 0.15)
		# Chegada em lago: no maximo 30 cm a cada 10 m nos ultimos 400 m (sem degrau na foz).
		if def.has("para"):
			for k in range(pts.size() - 2, maxi(pts.size() - 41, -1), -1):
				pts[k][2] = minf(pts[k][2], pts[k + 1][2] + 0.3)
		# No resto, corredeiras de no maximo 1,5 m a cada 10 m; so a cachoeira desenhada cai mais.
		for k in range(pts.size() - 2, -1, -1):
			var at := Vector2(pts[k][0], pts[k][1])
			if at.distance_to(MasterMap.FALLS) > 40.0:
				pts[k][2] = minf(pts[k][2], pts[k + 1][2] + 1.5)
		rivers.append({"id": def.id, "nome": def.nome, "w": def.w, "pontos": pts})


func _resolve_pois() -> void:
	for def in MasterMap.POIS:
		var poi: Dictionary = def.duplicate()
		var p := Vector2.ZERO
		match poi.get("auto", ""):
			"":
				p = poi.p
			"margem_sul":
				var l := _lake("espelho")
				p = l.c + Vector2(0, MasterMap.lake_radius(l, PI * 0.5) + 6.0)
			"margem_alto":
				var l := _lake("alto")
				p = l.c + Vector2(0, MasterMap.lake_radius(l, PI * 0.5) + 8.0)
			"queda_frio":
				p = _biggest_drop("frio")
			"meio_manso":
				var pts: Array = _river("manso").pontos
				var q: Array = pts[int(pts.size() * 0.45)]
				p = Vector2(q[0], q[1])
			"pico":
				p = _highest(Rect2(900, 500, 3300, 900))
		poi["x"] = snappedf(p.x, 0.01)
		poi["z"] = snappedf(p.y, 0.01)
		poi.erase("p")
		poi.erase("auto")
		poi["mirante"] = poi.get("mirante", false)
		pois.append(poi)


func _river(id: String) -> Dictionary:
	for r in rivers:
		if r.id == id:
			return r
	return {}


func _biggest_drop(id: String) -> Vector2:
	var pts: Array = _river(id).pontos
	var best := 0.0
	var at := Vector2(pts[0][0], pts[0][1])
	for k in range(3, pts.size()):
		var drop: float = pts[k - 3][2] - pts[k][2]
		if Vector2(pts[k][0], pts[k][1]).distance_to(MasterMap.FALLS) > 300.0:
			continue
		if drop > best:
			best = drop
			at = Vector2(pts[k - 1][0], pts[k - 1][1])
	print("    maior queda do %s: %.1f m em 30 m" % [id, best])
	return at


func _highest(area: Rect2) -> Vector2:
	var best := -FAR
	var at := area.get_center()
	var z := area.position.y
	while z < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var h := coarse_h(x, z)
			if h > best:
				best = h
				at = Vector2(x, z)
			x += 20.0
		z += 20.0
	return at


func _poi_pos(id: String) -> Vector2:
	if id == "inicio":
		return MasterMap.START
	for p in pois:
		if p.id == id:
			return Vector2(p.x, p.z)
	push_error("Ponto de trilha desconhecido: " + id)
	return Vector2.ZERO


func _trails() -> void:
	for def in MasterMap.TRAILS:
		var pts: Array = []
		for item in def:
			pts.append(_poi_pos(item) if item is String else item)
		var path := mm.meander(pts, 8.0, 18.0)
		var out: Array = []
		for p in path:
			out.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
		trails.append(out)


# --- Camada fina (2 m) ---

func _fine_height() -> void:
	var n := MasterMap.COARSE_PX
	var img := Image.create_from_data(n, n, false, Image.FORMAT_RF, h0.to_byte_array())
	img.resize(PX, PX, Image.INTERPOLATE_CUBIC)
	hf = img.get_data().to_float32_array()
	var detail := FastNoiseLite.new()
	detail.seed = MasterMap.SEED + 10
	detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	detail.frequency = 0.025          # por ponto de 2 m: ondas de ~80 m
	detail.fractal_octaves = 3
	var dimg := detail.get_image(PX, PX, false, false, true)
	var dv := dimg.get_data()         # L8: 0..255
	for k in hf.size():
		hf[k] += (dv[k] / 255.0 - 0.5) * 5.0


func idx(x: float, z: float) -> int:
	return clampi(int(z / SPACING), 0, PX - 1) * PX + clampi(int(x / SPACING), 0, PX - 1)


func _flatten_pois() -> void:
	for poi in pois:
		if poi.tipo in ["pier", "cachoeira", "margem", "ponte", "marco"]:
			continue
		var c := Vector2(poi.x, poi.z)
		var r: float = poi.raio * 0.8
		var target := hf[idx(c.x, c.y)]
		_each_pixel_near(c, c, r + 20.0, func(k: int, p: Vector2, _t: float, d: float):
			hf[k] = lerpf(target, hf[k], smoothstep(r, r + 20.0, d)))


## Chama f(indice, posicao, t, distancia) para cada ponto a menos de 'reach' do segmento a-b.
func _each_pixel_near(a: Vector2, b: Vector2, reach: float, f: Callable) -> void:
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(reach, reach)
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(reach, reach)
	var i0 := clampi(int(lo.x / SPACING), 0, PX - 1)
	var i1 := clampi(int(hi.x / SPACING) + 1, 0, PX - 1)
	var j0 := clampi(int(lo.y / SPACING), 0, PX - 1)
	var j1 := clampi(int(hi.y / SPACING) + 1, 0, PX - 1)
	var ab := b - a
	var len2 := maxf(ab.length_squared(), 0.0001)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var p := Vector2(i * SPACING, j * SPACING)
			var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			var d := p.distance_to(a + ab * t)
			if d <= reach:
				f.call(j * PX + i, p, t, d)


func _distance_fields() -> void:
	var total := PX * PX
	# Arrays compactados sao copiados por valor: redimensionar um por um.
	river_d.resize(total)
	river_wl.resize(total)
	river_w.resize(total)
	lake_sd.resize(total)
	lake_lvl.resize(total)
	trail_d.resize(total)
	river_d.fill(FAR)
	lake_sd.fill(FAR)
	trail_d.fill(FAR)
	for r in rivers:
		var pts: Array = r.pontos
		var w: float = r.w
		for k in pts.size() - 1:
			var a := Vector2(pts[k][0], pts[k][1])
			var b := Vector2(pts[k + 1][0], pts[k + 1][1])
			var la: float = pts[k][2]
			var lb: float = pts[k + 1][2]
			_each_pixel_near(a, b, w + BANK + 2.0, func(i: int, _p: Vector2, t: float, d: float):
				if d < river_d[i]:
					river_d[i] = d
					river_wl[i] = lerpf(la, lb, t)
					river_w[i] = w)
	for l in lakes:
		var reach: float = l.r * (1.0 + l.a + l.b) + SHORE + 5.0
		var c: Vector2 = l.c
		_each_pixel_near(c, c, reach, func(i: int, p: Vector2, _t: float, _d: float):
			var sd := MasterMap.lake_signed_distance(l, p)
			if sd < lake_sd[i]:
				lake_sd[i] = sd
				lake_lvl[i] = l.nivel)
	for tr in trails:
		for k in tr.size() - 1:
			var a := Vector2(tr[k][0], tr[k][1])
			var b := Vector2(tr[k + 1][0], tr[k + 1][1])
			_each_pixel_near(a, b, 5.0, func(i: int, _p: Vector2, _t: float, d: float):
				trail_d[i] = minf(trail_d[i], d))


func _carve() -> void:
	for k in hf.size():
		var h := hf[k]
		var rd := river_d[k]
		if rd < FAR:
			var w := river_w[k]
			var wl := river_wl[k]
			if rd < w:
				h = wl - 0.3 - 1.2 * (1.0 - (rd / w) * (rd / w))
			elif rd < w + BANK:
				var bank := wl + 0.2
				h = lerpf(bank, maxf(h, bank), smoothstep(0.0, 1.0, (rd - w) / BANK))
		var sd := lake_sd[k]
		if sd < FAR:
			var lvl := lake_lvl[k]
			if sd < 0.0:
				h = lvl - minf(6.0, 0.6 + -sd * 0.06)
			elif sd < SHORE and (rd >= FAR or rd > river_w[k] + BANK):
				# Praia: o chao sobe devagar a partir da agua, seja qual for o relevo.
				h = lerpf(lvl + 0.3 + sd * 0.04, h, smoothstep(0.0, SHORE, sd))
		hf[k] = h


# --- Cores ---

func _color_map() -> PackedByteArray:
	# Verdes vivos das referencias pintadas (09/12): campo claro, floresta mais funda.
	var cols := [Color(0.58, 0.80, 0.32), Color(0.42, 0.64, 0.27), Color(0.36, 0.54, 0.29),
		Color(0.62, 0.61, 0.57), Color(0.45, 0.52, 0.29)]
	var sunny := Color(0.80, 0.84, 0.36)     # manchas amarelo-esverdeadas (sol, flor miuda)
	var deep := Color(0.28, 0.50, 0.30)      # manchas verde-azuladas (sombra pintada)
	var dirt := Color(0.58, 0.47, 0.33)
	var wet := Color(0.47, 0.43, 0.36)
	var sand := Color(0.74, 0.68, 0.52)
	var rock := Color(0.82, 0.80, 0.76)
	var snow := Color(1.3, 1.32, 1.36)
	var vary := FastNoiseLite.new()
	vary.seed = MasterMap.SEED + 11
	vary.frequency = 0.04
	var vimg := vary.get_image(PX, PX, false, false, true).get_data()
	# Duas manchas grandes, como pinceladas largas de tinta.
	var paint := FastNoiseLite.new()
	paint.seed = MasterMap.SEED + 23
	paint.frequency = 0.012
	paint.fractal_octaves = 3
	var pimg := paint.get_image(PX, PX, false, false, true).get_data()
	var paint2 := FastNoiseLite.new()
	paint2.seed = MasterMap.SEED + 29
	paint2.frequency = 0.02
	var qimg := paint2.get_image(PX, PX, false, false, true).get_data()
	var out := PackedByteArray()
	out.resize(PX * PX * 4)
	for j in PX:
		for i in PX:
			var k := j * PX + i
			var x := i * SPACING
			var z := j * SPACING
			var h := hf[k]
			var c: Color = cols[coarse_biome(x, z)]
			c = c * (0.88 + 0.24 * vimg[k] / 255.0)
			var bio := coarse_biome(x, z)
			if bio != 3:
				var pa := pimg[k] / 255.0
				var pb := qimg[k] / 255.0
				c = c.lerp(sunny, smoothstep(0.62, 0.85, pa) * (0.55 if bio == 0 else 0.3))
				c = c.lerp(deep, smoothstep(0.6, 0.85, pb) * 0.45)
			# Inclinacao: rocha aparece sem tinta de bioma.
			var hx := hf[k + 1] - hf[k - 1] if i > 0 and i < PX - 1 else 0.0
			var hz := hf[k + PX] - hf[k - PX] if j > 0 and j < PX - 1 else 0.0
			var slope := Vector2(hx, hz).length() / (2.0 * SPACING)
			c = c.lerp(rock, smoothstep(0.55, 1.0, slope))
			c = c.lerp(snow, smoothstep(320.0, 380.0, h) * (1.0 - smoothstep(0.9, 1.4, slope)))
			var td := trail_d[k]
			if td < 3.5:
				c = c.lerp(dirt, 1.0 - smoothstep(1.6, 3.5, td))
			var rd := river_d[k]
			if rd < FAR:
				c = c.lerp(wet, 1.0 - smoothstep(river_w[k], river_w[k] + 4.0, rd))
			var sd := lake_sd[k]
			if sd < 8.0:
				c = c.lerp(sand, 1.0 - smoothstep(3.0, 8.0, sd))
			out[k * 4] = clampi(int(c.r * 200.0), 0, 255)
			out[k * 4 + 1] = clampi(int(c.g * 200.0), 0, 255)
			out[k * 4 + 2] = clampi(int(c.b * 200.0), 0, 255)
			out[k * 4 + 3] = 128
	return out


# --- Terreno ---

func _save_terrain(color: PackedByteArray) -> Terrain3D:
	var t := Time.get_ticks_msec()
	var himg := Image.create_from_data(PX, PX, false, Image.FORMAT_RF, hf.to_byte_array())
	var cimg := Image.create_from_data(PX, PX, false, Image.FORMAT_RGBA8, color)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TERRAIN_DIR))
	for f in DirAccess.get_files_at(TERRAIN_DIR):
		if f.begins_with("terrain3d") and f.ends_with(".res"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(TERRAIN_DIR.path_join(f)))
	var terrain := Terrain3D.new()
	root.add_child(terrain)
	await process_frame
	# region_size so vale depois que o no entra na arvore (descoberto em 06/12).
	terrain.change_region_size(Terrain3D.SIZE_512)
	terrain.vertex_spacing = SPACING
	await process_frame
	terrain.data.import_images([himg, null, cimg], Vector3.ZERO, 0.0, 1.0)
	terrain.data.save_directory(TERRAIN_DIR)
	print("  %-32s %6.1f s  (%d regioes)" % ["terreno", (Time.get_ticks_msec() - t) / 1000.0,
		terrain.data.get_region_count()])
	# Conferencia: a altura lida do terreno deve bater com a calculada.
	var probe := Vector2(2561.0, 4521.0)
	print("    conferencia de altura: terreno %.2f, mapa %.2f" % [
		terrain.data.get_height(Vector3(probe.x, 0, probe.y)), hf[idx(probe.x, probe.y)]])
	return terrain


func _poi_heights(terrain: Terrain3D) -> void:
	for poi in pois:
		poi["y"] = snappedf(terrain.data.get_height(Vector3(poi.x, 0, poi.z)), 0.01)


# --- Objetos ---

func _bake_cells(terrain: Terrain3D) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WorldGrid.CELLS_DIR))
	for f in DirAccess.get_files_at(WorldGrid.CELLS_DIR):
		if f.ends_with(".res"):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(WorldGrid.CELLS_DIR.path_join(f)))
	var total := 0
	var per_type := {}
	for cy in WorldGrid.CELLS_PER_SIDE:
		for cx in WorldGrid.CELLS_PER_SIDE:
			var cell := Vector2i(cx, cy)
			var data := _bake_cell(terrain, cell)
			total += data.count()
			for t in data.types:
				per_type[t] = per_type.get(t, 0) + 1
			var err := ResourceSaver.save(data, WorldGrid.cell_file(cell), ResourceSaver.FLAG_COMPRESS)
			if err != OK:
				push_error("Falha ao salvar celula %s: %s" % [cell, error_string(err)])
	print("    %d objetos; por tipo: %s" % [total, per_type])


func _bake_cell(terrain: Terrain3D, cell: Vector2i) -> CellData:
	var data := CellData.new()
	data.cell = cell
	data.generator_seed = MasterMap.SEED
	data.data_version = 3   # = SaveManager.WORLD_VERSION
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([MasterMap.SEED, cell.x, cell.y])
	var origin := WorldGrid.cell_origin(cell)
	# Ordem fixa. Nunca mudar sem migracao de save.
	#                                     campo  floresta conif  montanha pantano
	# 09/12: florestas mais densas (pedido do usuario; sombra por procuracao paga a conta).
	_scatter(terrain, data, rng, origin, PINE, 6.0, [0.01, 0.08, 0.50, 0.05, 0.03])
	_scatter(terrain, data, rng, origin, BROADLEAF, 7.0, [0.015, 0.46, 0.06, 0.0, 0.07])
	_scatter(terrain, data, rng, origin, ROCK, 16.0, [0.06, 0.15, 0.25, 0.5, 0.03])
	_scatter(terrain, data, rng, origin, BUSH, 10.0, [0.10, 0.26, 0.12, 0.04, 0.20])
	_scatter(terrain, data, rng, origin, BRANCH, 12.0, [0.02, 0.18, 0.14, 0.02, 0.06])
	_scatter(terrain, data, rng, origin, REED, 5.0, [0.0, 0.0, 0.0, 0.0, 0.12])
	_scatter(terrain, data, rng, origin, FERN, 5.0, [0.03, 0.42, 0.26, 0.0, 0.15])
	return data


## Grade com sorteio: cada casa de 'step' metros recebe no maximo 1 objeto.
func _scatter(terrain: Terrain3D, data: CellData, rng: RandomNumberGenerator, origin: Vector3,
		type_id: int, step: float, density: Array) -> void:
	var n := int(WorldGrid.CELL_SIZE / step)
	for gz in n:
		for gx in n:
			# Sorteios sempre na mesma ordem, aceito ou nao (mantem o resultado estavel).
			var x := origin.x + (gx + rng.randf_range(0.1, 0.9)) * step
			var z := origin.z + (gz + rng.randf_range(0.1, 0.9)) * step
			var roll := rng.randf()
			var yaw := rng.randf() * TAU
			var scale := rng.randf_range(0.75, 1.3)
			var k := idx(x, z)
			var rd := river_d[k]
			var sd := lake_sd[k]
			var near_water := (rd < FAR and rd > river_w[k] - 1.5 and rd < river_w[k] + 3.0) \
				or (sd > -3.0 and sd < 4.0)
			var p: float = density[coarse_biome(x, z)]
			if type_id == REED:
				p = maxf(p, 0.45 if near_water else 0.0)
			elif (rd < FAR and rd < river_w[k] + 1.5) or sd < 1.0:
				continue
			if roll > p or trail_d[k] < 3.0 or _near_poi(x, z):
				continue
			var h := terrain.data.get_height(Vector3(x, 0.0, z))
			if is_nan(h):
				continue
			var slope := _slope(k)
			if type_id in [PINE, BROADLEAF] and (h > 330.0 or slope > 0.7):
				continue
			# Galho, arbusto e junco ficavam "flutuando" em paredes de rocha.
			if type_id in [BUSH, BRANCH, REED, FERN] and slope > 0.55:
				continue
			var final_type := type_id
			if VARIANTS.has(type_id):
				var vs: Array = VARIANTS[type_id]
				final_type = vs[absi(hash(Vector2i(int(x * 10.0), int(z * 10.0)))) % vs.size()]
			data.add(final_type, Vector3(x, h, z), yaw, scale)


func _slope(k: int) -> float:
	var i := k % PX
	var j := k / PX
	if i < 1 or j < 1 or i > PX - 2 or j > PX - 2:
		return 0.0
	return Vector2(hf[k + 1] - hf[k - 1], hf[k + PX] - hf[k - PX]).length() / (2.0 * SPACING)


func _near_poi(x: float, z: float) -> bool:
	for poi in pois:
		var r: float = poi.raio * 0.9
		if Vector2(x - poi.x, z - poi.z).length_squared() < r * r:
			return true
	return false


# --- Saidas ---

func _save_json() -> void:
	var lk: Array = []
	for l in lakes:
		lk.append({"id": l.id, "nome": l.nome, "x": l.c.x, "z": l.c.y, "r": l.r, "a": l.a, "b": l.b, "nivel": l.nivel})
	var data := {
		"versao": 1,
		"semente": MasterMap.SEED,
		"inicio": [MasterMap.START.x, MasterMap.START.y],
		"lagos": lk,
		"rios": rivers,
		"trilhas": trails,
		"pontos": pois,
	}
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://world/mapa"))
	var f := FileAccess.open(MasterMap.JSON_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))


## Figura de 1024 px: cores do chao com sombreado de relevo, agua, trilhas e pontos.
func _preview(color: PackedByteArray) -> void:
	var size := 1024
	var s := 2  # passo do sombreado, em pontos
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var light := Vector3(-1, 1.6, -1).normalized()
	for j in size:
		for i in size:
			var fi := int(i * float(PX) / size)
			var fj := int(j * float(PX) / size)
			var k := fj * PX + fi
			var c := Color(color[k * 4] / 200.0, color[k * 4 + 1] / 200.0, color[k * 4 + 2] / 200.0)
			var i2 := mini(fi + s, PX - 1)
			var j2 := mini(fj + s, PX - 1)
			var dx := (hf[fj * PX + i2] - hf[k]) / (s * SPACING)
			var dz := (hf[j2 * PX + fi] - hf[k]) / (s * SPACING)
			var nrm := Vector3(-dx, 1.0, -dz).normalized()
			c = c * (0.55 + 0.6 * maxf(nrm.dot(light), 0.0))
			var water := lake_sd[k] < 0.0 or (river_d[k] < FAR and river_d[k] < river_w[k] + 2.0)
			if water:
				c = Color(0.25, 0.45, 0.62)
			img.set_pixel(i, j, c.clamp())
	for poi in pois:
		var cx := int(poi.x / WorldGrid.WORLD_SIZE * size)
		var cz := int(poi.z / WorldGrid.WORLD_SIZE * size)
		var col := Color(1.0, 0.85, 0.2) if poi.mirante else Color(0.95, 0.3, 0.2)
		img.fill_rect(Rect2i(cx - 4, cz - 4, 9, 9), Color.BLACK)
		img.fill_rect(Rect2i(cx - 3, cz - 3, 7, 7), col)
	var st := Vector2i(MasterMap.START / WorldGrid.WORLD_SIZE * size)
	img.fill_rect(Rect2i(st.x - 5, st.y - 5, 11, 11), Color.WHITE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://docs/img"))
	img.save_png("res://docs/img/mapa_mestre.png")

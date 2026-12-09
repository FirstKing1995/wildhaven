class_name MasterMap
extends RefCounted
## Mapa-mestre do WILDHAVEN (Fase 2). Define, por desenho + ruido com semente fixa:
## relevo grosso, lagos, rios, trilhas, biomas, pontos de interesse e o ponto de partida.
## Quem grava as camadas e o terreno e o World Baker (tools/bake_world.gd).
## O jogo le so o resultado: res://world/mapa/mapa.json.
##
## Coordenadas em metros: x para leste, z para o sul. Mundo de 5120 x 5120 m.
## Camada grossa: 1 pixel = 10 m (512 x 512).

const SEED := 1995
const COARSE := 10.0
const COARSE_PX := 512
const JSON_PATH := "res://world/mapa/mapa.json"

enum Biome { CAMPO, FLORESTA, CONIFERAS, MONTANHA, PANTANO }
const BIOME_NAMES := ["Campo", "Floresta temperada", "Coniferas", "Montanha", "Pantano"]

const START := Vector2(2560, 4520)
## Cachoeira: ponto do Rio Frio e direcao "rio acima".
const FALLS := Vector2(1850, 1600)
const FALLS_UP := Vector2(-0.486, -0.874)

## Lagos: centro, raio medio, ondulacao da margem. Nivel calculado pelo baker.
const LAKES := [
	{"id": "espelho", "nome": "Lago do Espelho", "c": Vector2(2560, 2560), "r": 380.0, "a": 0.12, "b": 0.07},
	{"id": "brejo", "nome": "Lagoa do Brejo", "c": Vector2(4250, 3720), "r": 150.0, "a": 0.18, "b": 0.08},
	{"id": "alto", "nome": "Lago Alto", "c": Vector2(3900, 1150), "r": 110.0, "a": 0.15, "b": 0.10},
]

## Rios: pontos de controle da nascente para a foz. 'para' = lago onde desagua.
const RIVERS := [
	{"id": "frio", "nome": "Rio Frio", "w": 6.0, "para": "espelho",
		"p": [Vector2(1450, 650), Vector2(1600, 1150), Vector2(1850, 1600), Vector2(2150, 2000), Vector2(2380, 2260)]},
	{"id": "claro", "nome": "Rio Claro", "w": 5.0, "para": "espelho",
		"p": [Vector2(3800, 1250), Vector2(3550, 1500), Vector2(3200, 1900), Vector2(2900, 2180), Vector2(2760, 2300)]},
	{"id": "manso", "nome": "Rio Manso", "w": 7.0, "de": "espelho", "para": "brejo",
		"p": [Vector2(2860, 2840), Vector2(3250, 3150), Vector2(3650, 3380), Vector2(4000, 3560), Vector2(4150, 3640)]},
]

## Pontos de interesse. 'auto' = posicao decidida pelo baker.
const POIS := [
	{"id": "acampamento", "nome": "Acampamento Antigo", "tipo": "acampamento", "p": Vector2(2770, 4290), "raio": 22.0},
	{"id": "rocha_partida", "nome": "Rocha Partida", "tipo": "rocha_partida", "p": Vector2(2320, 4630), "raio": 18.0},
	{"id": "cabana", "nome": "Cabana do Lenhador", "tipo": "cabana", "p": Vector2(2060, 3960), "raio": 22.0},
	{"id": "pedra_alta", "nome": "Mirante da Pedra Alta", "tipo": "torre", "p": Vector2(3150, 3760), "raio": 25.0, "mirante": true},
	{"id": "pier", "nome": "Margem do Lago do Espelho", "tipo": "pier", "auto": "margem_sul", "raio": 40.0},
	{"id": "ruinas", "nome": "Ruinas do Oeste", "tipo": "ruinas", "p": Vector2(1150, 3100), "raio": 30.0},
	{"id": "cachoeira", "nome": "Cachoeira do Rio Frio", "tipo": "cachoeira", "auto": "queda_frio", "raio": 45.0},
	{"id": "lago_alto", "nome": "Lago Alto", "tipo": "margem", "auto": "margem_alto", "raio": 45.0},
	{"id": "passarela", "nome": "Passarela do Brejo", "tipo": "passarela", "p": Vector2(4020, 3800), "raio": 30.0},
	{"id": "cacador", "nome": "Acampamento do Cacador", "tipo": "acampamento", "p": Vector2(1700, 2450), "raio": 22.0},
	{"id": "pico", "nome": "Pico do Vento", "tipo": "marco", "auto": "pico", "raio": 30.0, "mirante": true},
	{"id": "ponte", "nome": "Ponte Caida", "tipo": "ponte", "auto": "meio_manso", "raio": 28.0},
]

## Trilhas: sequencias de pontos (podem citar pontos de interesse pelo id).
const TRAILS := [
	["inicio", "acampamento", Vector2(2950, 4000), "pedra_alta"],
	["acampamento", Vector2(2450, 4150), "cabana", Vector2(1600, 3550), "ruinas"],
	["inicio", "rocha_partida"],
	[Vector2(3000, 3900), Vector2(2800, 3400), "pier"],
	["cabana", Vector2(2100, 3300), Vector2(1800, 2800), "cacador"],
]

var _hills := FastNoiseLite.new()
var _low := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _biome := FastNoiseLite.new()
var _meander := FastNoiseLite.new()


func _init() -> void:
	_hills.seed = SEED
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = 0.0016
	_hills.fractal_octaves = 4
	_low.seed = SEED + 1
	_low.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_low.frequency = 0.0005
	_low.fractal_octaves = 2
	_ridge.seed = SEED + 2
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.frequency = 0.0011
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 4
	_biome.seed = SEED + 3
	_biome.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_biome.frequency = 0.0022
	_biome.fractal_octaves = 3
	_meander.seed = SEED + 4
	_meander.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_meander.frequency = 0.004


## Relevo desenhado (sem rios nem lagos), em metros.
func macro_height(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := 48.0 + _low.get_noise_2d(x, z) * 14.0
	# Cordilheira ao norte.
	var north := smoothstep(2700.0, 500.0, z)
	var ridge := _ridge.get_noise_2d(x, z) * 0.5 + 0.5
	h += pow(north, 1.4) * (150.0 + ridge * ridge * 230.0)
	# Morros de coniferas a oeste.
	h += smoothstep(1900.0, 300.0, x) * (60.0 + 40.0 * (_low.get_noise_2d(x + 999.0, z) * 0.5 + 0.5))
	# Colinas gerais, mais calmas perto do inicio.
	var calm := _gauss(p, START, 520.0)
	h += _hills.get_noise_2d(x, z) * 22.0 * (1.0 - 0.75 * calm)
	# Bacia do lago e baixada do brejo.
	h -= 22.0 * _gauss(p, LAKES[0].c, 650.0)
	h -= 26.0 * _gauss(p, Vector2(4150, 3600), 750.0)
	# Morro isolado do mirante.
	h += 48.0 * _gauss(p, Vector2(3150, 3760), 130.0)
	# Degrau de rocha onde o Rio Frio vira cachoeira: lado de cima 14 m mais alto.
	var along := (p - FALLS).dot(FALLS_UP)
	h += 14.0 * smoothstep(-6.0, 6.0, along) * _gauss(p, FALLS, 260.0)
	# Borda do mundo: serras baixas fecham o vale (limite natural).
	var edge := minf(minf(x, z), minf(5120.0 - x, 5120.0 - z))
	h += smoothstep(320.0, 40.0, edge) * 110.0
	return h


func biome_at(x: float, z: float, h: float) -> int:
	var n := _biome.get_noise_2d(x, z)
	if h > 235.0:
		return Biome.MONTANHA
	var marsh := _gauss(Vector2(x, z), Vector2(4150, 3650), 520.0)
	if marsh + n * 0.3 > 0.55 and h < 45.0:
		return Biome.PANTANO
	if h > 150.0 or (x < 1500.0 + n * 400.0 and n > -0.35):
		return Biome.CONIFERAS
	var meadow := _gauss(Vector2(x, z), START, 380.0) * 1.2 + n * 0.8
	if meadow > 0.55 or n < -0.42:
		return Biome.CAMPO
	return Biome.FLORESTA


## Raio da margem de um lago na direcao 'ang'.
static func lake_radius(lake: Dictionary, ang: float) -> float:
	return lake.r * (1.0 + lake.a * sin(3.0 * ang + 0.7) + lake.b * sin(5.0 * ang + 2.1))


## Distancia com sinal ate a margem (negativa dentro do lago).
static func lake_signed_distance(lake: Dictionary, p: Vector2) -> float:
	var d: Vector2 = p - lake.c
	return d.length() - lake_radius(lake, d.angle())


## Rio com meandros: pontos a cada 'step' metros, deterministico.
func river_path(river: Dictionary, step: float = 10.0) -> PackedVector2Array:
	return meander(river.p, step, 35.0)


func meander(points: Array, step: float, amount: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var n := maxi(int(a.distance_to(b) / step), 1)
		var side := (b - a).normalized().orthogonal()
		for k in n:
			var t := float(k) / n
			var q := a.lerp(b, t)
			# Some nas pontas de cada trecho para os rios passarem pelos pontos desenhados.
			var fade := sin(t * PI)
			out.append(q + side * _meander.get_noise_2d(q.x, q.y) * amount * fade)
	out.append(points[-1])
	return out


static func _gauss(p: Vector2, c: Vector2, r: float) -> float:
	return exp(-p.distance_squared_to(c) / (r * r))


static func load_json() -> Dictionary:
	if not FileAccess.file_exists(JSON_PATH):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(JSON_PATH))
	return data if data is Dictionary else {}

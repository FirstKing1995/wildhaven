class_name PoiManager
extends Node3D
## Pontos de interesse: monta cada lugar, percebe quando o jogador chega (descoberta)
## e guarda o que ja foi descoberto ou avistado de um mirante.
## Inspirado na descoberta de locais de Skyrim (docs/MECANICAS_INSPIRADAS.md, itens 1 e 2).

signal discovered(poi: Dictionary, revealed: int)

## Distancia extra, alem do raio do lugar, em que ele conta como descoberto.
const DISCOVER_EXTRA := 12.0
## Um mirante revela os lugares ate esta distancia.
const LOOKOUT_RANGE := 1500.0

@export var player: Node3D
var pois: Array = []
## id -> true
var found: Dictionary = {}
var known: Dictionary = {}
var _timer := 0.0


func _ready() -> void:
	add_to_group(&"persist_world")


func build(map: Dictionary, ground: Callable) -> void:
	pois = map.get("pontos", [])
	var ctx := {"ground": ground, "map": map}
	for poi in pois:
		var root := Node3D.new()
		root.name = poi.id
		root.position = Vector3(poi.x, poi.y, poi.z)
		add_child(root)
		PoiBuilder.build(root, poi, ctx)


func _physics_process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or player == null:
		return
	_timer = 0.25
	var p := Vector2(player.global_position.x, player.global_position.z)
	for poi in pois:
		if found.has(poi.id):
			continue
		var r: float = poi.raio + DISCOVER_EXTRA
		if p.distance_squared_to(Vector2(poi.x, poi.z)) < r * r:
			discover(poi.id)


func discover(id: String) -> void:
	var poi := get_poi(id)
	if poi.is_empty() or found.has(id):
		return
	found[id] = true
	known[id] = true
	var revealed := 0
	if poi.get("mirante", false):
		for other in pois:
			if known.has(other.id):
				continue
			if Vector2(other.x, other.z).distance_to(Vector2(poi.x, poi.z)) < LOOKOUT_RANGE:
				known[other.id] = true
				revealed += 1
	discovered.emit(poi, revealed)


func get_poi(id: String) -> Dictionary:
	for poi in pois:
		if poi.id == id:
			return poi
	return {}


func persist_key() -> String:
	return "exploracao"


func save_state() -> Dictionary:
	return {"descobertos": found.keys(), "avistados": known.keys()}


func load_state(data: Dictionary) -> void:
	found.clear()
	known.clear()
	for id in data.get("descobertos", []):
		found[String(id)] = true
	for id in data.get("avistados", []):
		known[String(id)] = true

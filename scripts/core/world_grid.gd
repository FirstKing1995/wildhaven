class_name WorldGrid
extends RefCounted
## Numeros do mundo e conversoes entre posicao, celula e id de objeto.
## Ver docs/ARCHITECTURE.md secao 1.

const WORLD_SIZE := 5120.0
const REGION_SIZE := 1024.0
const CELL_SIZE := 256.0
const CELLS_PER_SIDE := 20
## Tamanho dos pedacos de desenho dentro de uma celula (MultiMesh por pedaco).
const CHUNK_SIZE := 64.0
const CHUNKS_PER_SIDE := 4
## Maximo de objetos base por celula (o id local cabe em 16 bits).
const IDS_PER_CELL := 65536
const CELLS_DIR := "res://world/cells/"


static func cell_of(pos: Vector3) -> Vector2i:
	return Vector2i(floori(pos.x / CELL_SIZE), floori(pos.z / CELL_SIZE))


static func cell_index(cell: Vector2i) -> int:
	return cell.y * CELLS_PER_SIDE + cell.x


static func cell_from_index(index: int) -> Vector2i:
	return Vector2i(index % CELLS_PER_SIDE, floori(float(index) / CELLS_PER_SIDE))


static func is_inside_world(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < CELLS_PER_SIDE and cell.y < CELLS_PER_SIDE


static func cell_origin(cell: Vector2i) -> Vector3:
	return Vector3(cell.x * CELL_SIZE, 0.0, cell.y * CELL_SIZE)


static func cell_center(cell: Vector2i) -> Vector3:
	return cell_origin(cell) + Vector3(CELL_SIZE * 0.5, 0.0, CELL_SIZE * 0.5)


static func object_id(cell: Vector2i, local_index: int) -> int:
	return cell_index(cell) * IDS_PER_CELL + local_index


static func cell_of_object(id: int) -> Vector2i:
	return cell_from_index(floori(float(id) / IDS_PER_CELL))


static func local_of_object(id: int) -> int:
	return id % IDS_PER_CELL


static func cell_key(cell: Vector2i) -> String:
	return "c_%02d_%02d" % [cell.x, cell.y]


static func cell_file(cell: Vector2i) -> String:
	return CELLS_DIR + cell_key(cell) + ".res"


## Distancia em celulas no estilo "quadrado" (Chebyshev).
static func cell_distance(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

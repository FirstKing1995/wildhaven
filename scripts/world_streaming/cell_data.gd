class_name CellData
extends Resource
## Dados base de uma celula de 256 m, gerados pelo World Baker.
## O indice no array e o id local do objeto: NUNCA reordenar depois de haver saves.

@export var cell: Vector2i = Vector2i.ZERO
@export var data_version: int = 1
@export var generator_seed: int = 0
@export var types: PackedByteArray = PackedByteArray()
@export var positions: PackedVector3Array = PackedVector3Array()
@export var yaws: PackedFloat32Array = PackedFloat32Array()
@export var scales: PackedFloat32Array = PackedFloat32Array()


func count() -> int:
	return types.size()


func add(type_id: int, pos: Vector3, yaw: float, scale: float) -> void:
	types.append(type_id)
	positions.append(pos)
	yaws.append(yaw)
	scales.append(scale)

extends Node
## Sinais globais entre sistemas distantes. Nao guarda estado.

signal world_object_changed(object_id: int, new_type: int)
signal world_object_removed(object_id: int)
signal placed_object_added(cell: Vector2i, uid: int)
signal placed_object_removed(cell: Vector2i, uid: int)
signal cell_loaded(cell: Vector2i, level: int)
signal cell_unloaded(cell: Vector2i)
signal game_saved(info: Dictionary)
signal game_loaded(info: Dictionary)
signal notice(text: String)

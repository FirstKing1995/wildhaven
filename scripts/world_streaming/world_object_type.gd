class_name WorldObjectType
extends Resource
## Um tipo de objeto do mundo (arvore, pedra, arbusto, toco).
## Conteudo novo = novo arquivo .tres em data/world/, sem mexer em codigo.

enum Interaction { NONE, CUT, PICK_UP }

@export var type_id: int = 0
@export var display_name: String = ""
@export_group("Visual")
@export var mesh_near: Mesh
@export var mesh_far: Mesh
## Altura do centro da malha acima do chao (as malhas primitivas sao centradas).
@export var mesh_offset_y: float = 0.0
## Ate esta distancia usa mesh_near; depois mesh_far ate far_end.
@export var near_end: float = 120.0
@export var far_end: float = 640.0
## Malha intermediaria (opcional): entre near_end e mid_end, antes do mesh_far.
@export var mesh_mid: Mesh
@export var mid_end: float = 0.0
@export var cast_shadows_mid: bool = true
@export var cast_shadows_near: bool = true
@export var cast_shadows_far: bool = false
## Aparece nas celulas distantes (nivel FAR), com mesh_far e sem sombra. So arvores.
@export var visible_distant: bool = false
## Malha das celulas distantes (alem de ~700 m). Vazia = usa mesh_far.
@export var mesh_distant: Mesh
## Fracao dos objetos que aparece nas celulas distantes (o resto some na neblina).
@export_range(0.05, 1.0) var distant_keep: float = 0.5
@export_group("Colisao")
@export var has_collision: bool = true
## Se falso, a mira acerta mas o jogador atravessa (arbustos).
@export var blocks_movement: bool = true
@export var collision_radius: float = 0.5
@export var collision_height: float = 3.0
@export_group("Interacao")
@export var interaction: Interaction = Interaction.NONE
## Tipo que fica no lugar apos a interacao (-1 = some).
@export var becomes_type: int = -1
@export var yield_item: StringName = &""
@export var yield_amount: int = 1

class_name InputSetup
extends RefCounted
## Cria as acoes de controle em tempo de execucao (teclas fisicas, layout ABNT ou US).

const ACTIONS := {
	&"mover_frente": [KEY_W],
	&"mover_tras": [KEY_S],
	&"mover_esquerda": [KEY_A],
	&"mover_direita": [KEY_D],
	&"correr": [KEY_SHIFT],
	&"pular": [KEY_SPACE],
	&"interagir": [KEY_E],
	&"colocar_caixa": [KEY_B],
	&"voo_livre": [KEY_F],
	&"salvar": [KEY_F5],
	&"carregar": [KEY_F9],
	&"depuracao": [KEY_F3],
	&"liberar_mouse": [KEY_ESCAPE],
}


static func ensure_actions() -> void:
	for action: StringName in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: Key in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)

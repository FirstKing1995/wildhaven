---
name: godot-4-development
description: Regras de código Godot 4.7 + GDScript do WILDHAVEN — cenas, nós, Signals, Resources, autoloads, tipagem, física e como verificar o projeto pela linha de comando. Use antes de escrever ou revisar qualquer script .gd, cena .tscn ou recurso .tres deste projeto.
---

# Godot 4 no WILDHAVEN

Versão travada: **Godot 4.7.2-stable**. Executável portátil em `C:\Stack\apps\Godot\` (console: `Godot_v4.7.2-stable_win64_console.exe`).

## Antes de usar uma API
- Confirme na documentação da versão (`https://docs.godotengine.org/en/4.7/`). Não use nomes do Godot 3 (`KinematicBody`, `export var`, `yield`, `instance()`, `connect("sinal", self, "metodo")`).
- Equivalências 4.x: `CharacterBody3D`, `@export`, `await`, `instantiate()`, `sinal.connect(metodo)`, `@onready`.
- Se não tiver certeza de que um método existe, diga isso e verifique; não invente.

## Estilo
- Tipagem estática sempre: `var speed: float = 5.0`, `func take(item: ItemData, amount: int) -> bool:`.
- `class_name` em scripts reutilizáveis. Um script = uma responsabilidade; acima de ~300 linhas, dividir.
- snake_case para arquivos, funções e variáveis; PascalCase para classes e nós.
- Sinais no passado: `item_added`, `temperature_changed`.
- Sem `get_node("../../..")` frágil: use `@export var alvo: Node3D` ou grupos.

## Dados
- Conteúdo é `Resource` com `class_name` (ex.: `ItemData extends Resource`) salvo como `.tres` em `data/`.
- Ids de conteúdo são `StringName` legíveis (`&"wood_log"`). O `Registry` (autoload) indexa tudo ao iniciar.
- Nunca modificar um `.tres` compartilhado em tempo de jogo; para estado por instância use `resource.duplicate()` ou um dicionário próprio.

## Comunicação
- Filho → pai: sinal. Pai → filho: chamada direta. Entre sistemas distantes: `EventBus` (autoload só com sinais).
- Interface só escuta; nunca é dona de dados de jogo.

## Física e desempenho básico
- Colisores simples (cápsula, caixa, esfera). `ConcavePolygonShape3D` só para estático grande e raro.
- Camadas de colisão nomeadas em Project Settings (1 mundo, 2 jogador, 3 interativo, 4 animais, 5 construção, 6 prévia de construção).
- Lógica pesada fora de `_process` quando possível: `Timer`, intervalos, ou espalhar por quadros.

## Verificar sem abrir o editor
- Checar erros de script: `Godot_v4.7.2-stable_win64_console.exe --headless --path <projeto> --check-only --script res://caminho.gd` (confirme as flags com `--help` da versão instalada antes de confiar).
- Importar/reimportar: `--headless --path <projeto> --import`.
- Testes: cenas em `tests/` que rodam com `--headless` e saem com código de erro; nada de framework externo sem aprovação.
- "Testado" só quando rodou. Se só foi escrito, diga "escrito, não testado".

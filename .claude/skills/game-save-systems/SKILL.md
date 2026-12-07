---
name: game-save-systems
description: Save do WILDHAVEN — estrutura do slot, deltas por célula, escrita atômica, backup, versão e migrações, autosave e recuperação de arquivo corrompido. Use ao criar ou alterar qualquer dado que precise sobreviver a fechar o jogo.
---

# Save no WILDHAVEN

## Estrutura
```
user://saves/slot_N/meta.json      {save_version, game_version, created, updated, play_seconds}
user://saves/slot_N/player.json    posição, rotação, atributos, inventário, equipamento
user://saves/slot_N/world.json     hora, clima, flags globais, população animal resumida
user://saves/slot_N/cells/c_X_Y.json   delta da célula
user://saves/slot_N.bak/           cópia do save anterior completo
```

## Regras
1. Salvar **diferenças**, nunca o mundo inteiro. Célula sem mudança não tem arquivo.
2. Só regravar células sujas (`dirty = true` quando algo muda).
3. Escrita atômica: escrever `arquivo.tmp`, `flush`, conferir que lê de volta, depois `DirAccess.rename_absolute` por cima do antigo.
4. Antes de um save completo, copiar o slot para `.bak`.
5. Todo arquivo tem `save_version`. Ao carregar versão antiga, aplicar migrações em ordem (`_migrate_1_to_2(data)`...). Nunca apagar save velho.
6. Arquivo ilegível → tentar `.bak` → avisar o jogador com mensagem clara. Nunca travar o jogo.
7. Vetores e transformações em JSON como listas de números (`[x, y, z]`), não como texto `"(1, 2, 3)"`.
8. Autosave: a cada N minutos (configurável), ao dormir e ao sair. Espalhar a gravação das células por quadros ou usar thread só para escrever bytes já serializados.
9. Ids de objetos do mundo são estáveis (ver Skill `godot-3d-open-world`). Mudança nos dados base = migração.

## O que cada sistema implementa
- `func save_state() -> Dictionary` e `func load_state(data: Dictionary) -> void`.
- O `SaveManager` só orquestra; não conhece detalhes de inventário, animais etc.

## Teste mínimo obrigatório
Mudar algo → salvar → fechar → abrir → conferir. Repetir com uma célula descarregada no meio. Corromper um arquivo de propósito e ver a recuperação pelo `.bak`.

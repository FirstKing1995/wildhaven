---
name: godot-3d-open-world
description: Streaming de mundo aberto do WILDHAVEN — grade de regiões de 1024 m e células de 256 m, WorldStreamer, carga em thread com orçamento por quadro, MultiMesh por célula, LOD em faixas, ids estáveis e delta de persistência. Use ao mexer em WorldStreamer, Cell, ResourceNode, World Baker ou em qualquer coisa que dependa de distância ao jogador.
---

# Mundo aberto no WILDHAVEN

Fonte da verdade: `docs/ARCHITECTURE.md` §1–2. Esta Skill resume as regras práticas.

## Grade
- Mundo 5120 m; região 1024 m (5×5); célula 256 m (20×20 = 400).
- `Vector2i cell = Vector2i(floori(pos.x / 256.0), floori(pos.z / 256.0))`. Posições salvas são globais.
- Origem do mundo em (0,0,0) no canto da região (0,0). Em 5 km a precisão de float32 ainda é suficiente (erro < 1 mm); não implementar "origin shifting" sem medir tremor.

## Camadas e quem cuida
- Terreno e grama: Terrain3D. Não colocar objetos interativos no instanciador do Terrain3D (sem colisão, sem remoção individual em jogo).
- Interativos (árvore, pedra, arbusto, galho): dados base da célula + delta do save, desenhados por `MultiMeshInstance3D` por tipo e por célula.
- Construções e objetos do jogador: cenas leves, guardadas na célula do seu centro, raio de carga maior.

## Carregamento
1. `WorldStreamer` vigia a célula do jogador.
2. Entra a ≤ 1 célula (3×3), sai a > 2 (histerese). Priorizar células na direção do movimento.
3. Ler com `ResourceLoader.load_threaded_request(path)` e consultar `load_threaded_get_status`.
4. Montar na árvore de cena com orçamento: medir `Time.get_ticks_usec()` e parar ao passar ~2000 µs no quadro.
5. Descarregar: gravar delta se suja, `queue_free()` dos nós, liberar MultiMesh.
- Nunca chamar `add_child` de outra thread. Thread só lê/calcula; a montagem é no thread principal.

## Faixas de detalhe (iniciais, ajustar pela medição)
| Distância | Representação | Colisão | Lógica |
|---|---|---|---|
| ≤ 80 m | MultiMesh LOD0 + colisor simples | sim | sim |
| ≤ 384 m | MultiMesh LOD1 | não | não |
| ≤ 640 m | MultiMesh LOD2 | não | não |
| resto | impostor por região | não | não |

Use `visibility_range_begin/end` nas instâncias de malha para trocar LOD sem script quando possível.

## Interação com instância de MultiMesh
- Colisores perto do jogador guardam `meta("object_id")`. A mira lê o id, o streamer aplica o delta e reconstrói só aquela MultiMesh (ou zera a escala da instância e reconstrói depois).

## Ids e persistência
- `id = cell_index * 65536 + local_index`, `cell_index = cy * 20 + cx`.
- O World Baker é determinístico (semente fixa). Mudou o algoritmo depois de haver saves? Exige migração.
- Delta da célula: `{"removed": [ids], "states": {id: {...}}, "placed": [...]}`.

## Regeneração
- Só regenera se a célula estiver descarregada ou o objeto fora do campo de visão e a > 60 m.

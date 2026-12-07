---
name: game-performance-optimization
description: Como medir e otimizar o WILDHAVEN no PC modesto de referência (Radeon R7 240) — monitores do Godot, painel de depuração, metas, ordem de suspeitos (draw calls, sombras, vegetação, física, scripts) e registro em PERFORMANCE.md. Use quando algo estiver lento, antes de ligar um efeito gráfico novo e ao fechar o portão de uma fase.
---

# Desempenho no WILDHAVEN

## Regra
Medir antes de otimizar, medir depois de otimizar, registrar em `docs/PERFORMANCE.md`. Sem número, não houve otimização.

## O que medir (Godot 4.7)
- `Performance.get_monitor(...)` com `Performance.TIME_FPS`, `TIME_PROCESS`, `TIME_PHYSICS_PROCESS`, `MEMORY_STATIC`, `RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, `RENDER_TOTAL_OBJECTS_IN_FRAME`, `RENDER_VIDEO_MEM_USED`, `OBJECT_NODE_COUNT`. Confirmar os nomes na doc da versão.
- Painel de depuração do jogo (F3) mostra tudo acima + células carregadas + objetos ativos + pior quadro dos últimos 5 s.
- Profiler e Visual Profiler do editor para achar a função ou a etapa de render culpada.
- 1% mínimo: guardar os tempos de quadro de 60 s e pegar o percentil 99.

## Roteiro de teste fixo
1. Cena de teste, posição inicial fixa, mesma hora do dia.
2. 60 s parado olhando a floresta, 60 s correndo numa rota fixa, 1 voo a 60 m/s cruzando 8 células.
3. Anotar renderizador, resolução, predefinição e versão.

## Ordem dos suspeitos
1. **Draw calls** (alvo inicial < 1.500 na R7 240): MultiMesh por tipo, materiais compartilhados, atlas.
2. **Sombras**: menos cascatas, distância menor, objetos pequenos sem sombra (`cast_shadow = off`).
3. **Vegetação**: raio e densidade da grama, LOD e `visibility_range` das árvores.
4. **Física**: colisores só perto, formas simples, menos corpos ativos.
5. **Scripts**: nada pesado em `_process`/`_physics_process` de centenas de nós; IA de animal distante em intervalos.
6. **Carregamento**: picos ao cruzar célula → mais thread, menos trabalho por quadro.
7. **Efeitos de tela**: SSAO, SSR, glow, volumétrico — um por vez, medindo.

## Cuidados com a R7 240
- Pouca VRAM e banda: texturas 1K na maioria, 2K só onde a câmera chega perto; compressão VRAM ligada na importação.
- Testar Compatibility e Forward+ com a mesma cena antes de escolher.
- Resolução de render com escala (`scaling_3d_scale`) é a alavanca mais barata.

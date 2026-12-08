# WILDHAVEN

Jogo de sobrevivência em mundo aberto (Godot 4.7.2 + Terrain3D 1.1.0).

**Fase atual: 0 — Prova de Arquitetura.** Ainda não é o jogo: são formas provisórias
(cones = árvores, esferas = pedras e arbustos) num terreno de 2 × 2 km, para provar que
o carregamento por células, o desempenho e o save funcionam antes de construir o resto.

Jogar no navegador: https://firstking1995.github.io/wildhaven/

## Controles
WASD andar · Shift correr · C agachar · Espaço pular · Mouse olhar (clique na tela para prender o mouse)
E cortar árvore / pegar pedra, arbusto ou caixa · B colocar caixa · F voo livre (60 m/s)
F5 salvar · F9 carregar · F3 painel de números · Esc pausa e opções

O jogo salva sozinho a cada 2 minutos e carrega o último save ao abrir.

## Documentos
- `docs/GDD.md` visão do jogo · `docs/ARCHITECTURE.md` arquitetura · `docs/ROADMAP.md` fases
- `docs/PERFORMANCE.md` medições · `docs/COMMUNITY_RESEARCH.md` pesquisa com jogadores

## Gerar o mundo e testar (pasta do projeto)
```
Godot_console.exe --headless --path . --script res://tools/bake_world.gd -- --area=proto
Godot_console.exe --path . -- --bench=rota          (desempenho)
Godot_console.exe --headless --path . -- --bench=persist        (10 idas e voltas)
Godot_console.exe --headless --path . -- --bench=persist_check  (confere após reabrir)
```

Licenças: Godot (MIT), Terrain3D (MIT, `addons/terrain_3d/LICENSE.txt`). Ver `docs/ASSET_LICENSES.md`.

# WILDHAVEN — Changelog

## 09/12/2026 (tarde) — 60 FPS no Baixo, floresta densa, flores
- Teste `--bench=perfil`: mede o custo de cada parte na placa de vídeo.
- Texturas do pacote com mipmaps e compressão VRAM (estavam cruas): floresta 56 → 31 ms.
- Sombra por procuração: árvore de perto sem sombra, versão simples projeta a sombra. Plantas pequenas sem sombra. Sombras mais curtas e filtro por qualidade.
- Céu: nuvens de textura pronta (8 ms → ~0). Shaders de vento sem inversão de matriz. Anisotrópico, brilho bicúbico, malha e sombra do terreno por qualidade. Escala de render Médio 80%.
- Limite de FPS (padrão 60, menu Esc) e 15 FPS fora de foco. Qualidade padrão: Baixo.
- Mundo regerado (versão 3): campos verdes com manchas pintadas, florestas ~1,6x mais densas, mais samambaias. Saves antigos mantêm jogador e descobertas; mudanças nas células são descartadas.
- Flores feitas por código (branco, amarelo, lilás) em manchas nos campos, com a grama mais baixa ali; trevos e cogumelos na mata; pedrinhas. `tools/importar_detalhes.gd`.

## 09/12/2026 — Grama densa, céu pintado e luz (pesquisa de mods)
- Pesquisa em `PESQUISA_VISUAL.md`: ideias de Ghost of Tsushima, mods de Skyrim (grama, cache, DynDOLOD, Upscaler, Community Shaders) e shaders de Minecraft.
- Grama: dois anéis (tufo cheio de 14 folhas perto, tufo leve longe), ~4x mais densa, manchas altas e secas por ruído, normal arredondada, base escura, cor que funde com o chão ao longe.
- Vento global (`wh_wind`) com rajadas que correm pelo campo, usado pela grama e pelas árvores. A grama se abre onde o jogador pisa (`wh_player_pos`).
- Céu pintado (`shaders/ceu.gdshader`): degradê, halo do sol, lado do sol mais quente, nuvens paradas.
- Luz ambiente azulada e sol mais quente (sombra fria, luz quente, como nas referências).
- Qualidade: escala de render com FSR 1 (Baixo 67%, Médio 85%), SSIL no Ultra, neblina volumétrica no Alto e Ultra. Teste: `--sem-volumetrica`.
- `docs/.gdignore`: o Godot não importa mais as imagens da documentação.

## 08/12/2026 (noite) — Fase 2: visual novo (bonito acima de leve)
- Direção nova do usuário: o jogo é instalado e pode ser pesado. Direção de arte em `DIRECAO_DE_ARTE.md` (a partir de 4 referências).
- Pacote CC0 **Stylized Nature MegaKit** (Quaternius) em `assets/terceiros/quaternius_nature`: 4 pinheiros, 4 folhosas, 3 pedras, 2 arbustos e samambaia.
- `tools/importar_pacote.gd` (roda com janela): junta as partes, ajusta altura, gera 4 níveis de detalhe (perto, médio, impostor de 4 triângulos, distante) e grava os `.tres` (variantes com type_id 7–16).
- Impostor: a árvore é fotografada de frente e de lado e vira dois planos cruzados para longe.
- Shader `shaders/folhagem.gdshader`: vento, topo mais claro, luz atravessando a folha.
- Céu, sol mais baixo e quente, neblina azul-esverdeada, brilho, oclusão de ambiente, saturação.
- Qualidade gráfica Baixo/Médio/Alto/Ultra no menu (Esc): sombras, efeitos, MSAA e distância de detalhe. Teste: `--qualidade=N`.
- Mundo regerado: variantes escolhidas pela posição + samambaias (324 mil objetos).
- `--bench=foto` agora tira 4 vistas (início, folhosas, pinheiros, lago).

## 08/12/2026 — Fase 1: personagem e controle
- Jogador dividido em quatro scripts: corpo (`player.gd`), câmera (`player_camera.gd`), mira e coleta (`player_interaction.gd`) e passos (`footsteps.gd`).
- Origem do jogador agora fica nos pés; saves da Fase 0 são convertidos ao carregar.
- Movimento com aceleração, agachar, degraus, rampas, pulo com tolerância.
- Novo autoload `GameSettings` (opções em `user://settings.cfg`) e menu de pausa no Esc.
- Sons de passo provisórios gerados por código (sem arquivo de terceiros); trocar por gravações CC0 na Fase 13.
- Teste `--bench=movimento` com pista suspensa: 14 de 14. `persist`, `persist_check` e `rota` continuam passando (rota igual à Fase 0).

## 07/12/2026 (madrugada) — Fase 0: ajustes
- Floresta distante: terceiro nível de célula (FAR) com só as árvores simples até ~2 km.
- Tela de carregamento: shaders compilam atrás dela.
- Streamer: cache de quais células existem (varredura de 5,6 ms para 0,7 ms).
- Teste de rota: captura e teletransporte fora da medição; log de picos acima de 40 ms.
- No navegador o mouse só é preso depois do clique ("Clique na tela para jogar").
- Versão Windows publicada como release v0.0.1-fase0.

## 06/12/2026 (noite) — Fase 0: Prova de Arquitetura
- Instalados (portáteis, conferidos por checksum): Godot 4.7.2 em `C:\Stack\apps\Godot` (modo autocontido) e modelos de exportação Web/Windows; Terrain3D 1.1.0 em `addons/terrain_3d`.
- World Baker (`tools/bake_world.gd`): relevo por ruído, terreno 2×2 regiões, 64 células com 21.271 objetos; mapa sintético de 25 regiões para teste de memória.
- WorldStreamer + CellRuntime: carga em thread, montagem em passos, histerese, MultiMesh por pedaço de 64 m, colisão no PhysicsServer.
- WorldState + SaveManager: delta por célula, JSON, escrita segura, cópia de segurança, versão do save.
- Jogador provisório (andar, correr, pular, voo livre, cortar, pegar, colocar caixa), painel F3.
- Testes automáticos: `--bench=rota`, `persist`, `persist_check`, `foto`.
- Resultados na R7 240: ver `PERFORMANCE.md`. Portão aprovado com pendências.
- Repositório público FirstKing1995/wildhaven; versão web no GitHub Pages (`tools/publicar_web.sh`).

## 06/12/2026 — Preparação técnica
- Auditoria de versões: Godot 4.7.2-stable, Terrain3D 1.1.0-stable (Godot 4.5–4.8, MIT), Blender 5.2 LTS (já instalado).
- Documentos criados: CLAUDE.md, GDD.md, ARCHITECTURE.md, ROADMAP.md, COMMUNITY_RESEARCH.md, ASSET_LICENSES.md, PERFORMANCE.md.
- Skills do projeto criadas em `.claude/skills/`.
- Decisão do usuário: manter os 25 km² como meta, mas provar carregamento, desempenho e persistência com 4 regiões antes de qualquer sistema de jogo (Fase 0).
- Nenhum código escrito. Nada instalado.

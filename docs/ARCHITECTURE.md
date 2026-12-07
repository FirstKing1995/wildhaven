# WILDHAVEN — Arquitetura técnica

Versão 0.2 — 06/12/2026. **Status: Fase 0 implementada e medida; aguardando o teste do usuário.**
Tudo marcado com **[PROVAR]** é hipótese e só vira decisão depois da Prova de Arquitetura (Fase 0 do roadmap).

---

## 1. Os números do mundo

O mundo é planejado com 5.120 × 5.120 m (≈ 26 km²). Usamos 5.120 em vez de 5.000 porque o Terrain3D trabalha com regiões de tamanho potência de 2; assim as contas fecham sem sobra.

| Nível | Tamanho | Quantidade | Para que serve |
|---|---|---|---|
| Mundo | 5.120 m | 1 | Mapa-mestre, coordenadas globais |
| Região | 1.024 m (≈ 1 km²) | 5 × 5 = 25 | Unidade do terreno (Terrain3D) e do design (bioma, tema, pontos de interesse) |
| Célula | 256 m | 4 × 4 por região = 400 | Unidade de carregamento de conteúdo e de save |

Coordenada de célula: `cell = floor(posição / 256)`, de (0,0) a (19,19). Toda posição salva é global (em metros), nunca relativa a uma cena.

## 2. Camadas do mundo

A ideia central: **o terreno e o conteúdo são carregados de jeitos diferentes.**

```
Camada 1  Terreno (altura, textura)        -> Terrain3D, LOD automático (clipmap)
Camada 2  Vegetação decorativa (grama)     -> Terrain3D, gerada na GPU, sem colisão
Camada 3  Conteúdo interativo por célula   -> nosso WorldStreamer (árvores, pedras, plantas)
Camada 4  Coisas do jogador por célula     -> nosso WorldStreamer (construções, baús, fogueiras)
Camada 5  Seres vivos                      -> AnimalDirector (população virtual + IA por distância)
Camada 6  Céu, clima, hora                 -> autoloads globais, não dependem de célula
```

### 2.1 Terreno (Terrain3D 1.1.0)

- Um único nó `Terrain3D` com `region_size = 1024`. As 25 regiões do mapa = 25 regiões do Terrain3D.
- O Terrain3D só gasta memória com regiões que existem e desenha o relevo distante com LOD próprio. Isso resolve "ver a montanha lá longe" sem trabalho nosso.
- Colisão: modo **Dynamic / Game** (só gera colisão em volta do jogador, raio padrão 64). É o mais leve.
- Memória estimada: cada região de 1024² guarda altura (4 MB), controle de textura (4 MB) e cor (4 MB) ≈ 12 MB. As 25 regiões ≈ 300 MB. Se for demais para a placa de vídeo, a alternativa é `vertex_spacing = 2` (um vértice a cada 2 m), que divide por 4: ≈ 75 MB. **[PROVAR]** qual dos dois cabe e fica bonito.
- **Risco conhecido:** a documentação do Terrain3D não descreve carregar e descarregar regiões durante o jogo. Plano A: as 25 regiões ficam sempre carregadas (300 MB ou 75 MB é aceitável). Plano B, se não couber: dividir em mais de um nó ou usar a API de regiões do Terrain3D. **[PROVAR]** na Fase 0, com um mapa sintético de 25 regiões.

### 2.2 Vegetação decorativa

Grama, flores pequenas e detalhes do chão usam o instanciador do Terrain3D (MultiMesh em células de 32 m, LOD por distância, sem colisão). O jogador não interage com isso, então não precisa de save.

### 2.3 Conteúdo interativo (o coração do streaming)

Árvores, pedras, arbustos, plantas coletáveis e galhos **não** usam o instanciador do Terrain3D, porque ele não tem colisão nem API documentada para remover uma instância durante o jogo. Usamos um sistema próprio:

1. **Dados base da célula** (`world/cells/c_X_Y.tres`): lista compacta de objetos `{id, tipo, posição, rotação, escala}`. Gerada uma vez pelo **World Baker** a partir do mapa-mestre e de uma semente fixa.
2. **Delta do jogador** (no save): o que mudou naquela célula — ids removidos, ids com estado novo (árvore virou toco, arbusto sem frutas até o dia X).
3. Ao carregar a célula: `objetos visíveis = base − removidos + estados`.

Como desenhar milhares de árvores sem pesar:

| Faixa de distância | O que existe | Custo |
|---|---|---|
| Perto (célula atual + vizinhas, ~384 m) | MultiMesh LOD0/LOD1 + colisores simples (cápsula no tronco) só até ~80 m | Completo |
| Médio (até 2 células, ~640 m) | MultiMesh LOD2, sem colisão, sem lógica | Baixo |
| Longe (resto do mapa) | Impostor (cartão com foto da árvore) agrupado por região | Mínimo |

- Interagir: o raio da mira acerta o colisor; o colisor sabe `id` do objeto; o `WorldStreamer` aplica a mudança, refaz a MultiMesh da célula e marca a célula como "suja" para o save.
- Árvore cortada vira toco (tipo novo no delta). Recurso renovável tem `regrows_at` (hora do jogo); só reaparece se a célula estiver fora da vista do jogador, para não "brotar" na frente dele.
- **Ids estáveis:** `id = índice_da_célula × 65.536 + índice_local`. Depois que o jogo tiver jogadores, os dados base de uma célula nunca são reordenados; mudança no mapa exige migração de save. Este é o risco mais sério de longo prazo do projeto e está no `ROADMAP.md`.

### 2.4 Carregamento sem engasgo

- `WorldStreamer` (autoload) acompanha a célula do jogador. Ao mudar de célula, enfileira as que entram e as que saem.
- Leitura dos dados em segundo plano (`ResourceLoader.load_threaded_request`).
- Montagem na cena com orçamento de tempo por quadro (ex.: no máximo 2 ms por frame); o resto fica para o frame seguinte.
- Histerese: uma célula entra a 1 célula de distância, mas só sai a 2. Evita carregar/descarregar repetido ao andar na borda.
- Antecipação: olha a direção e a velocidade do jogador e prioriza as células à frente.
- Construções do jogador ficam carregadas num raio maior que árvores, para a casa nunca sumir da vista.

### 2.5 Construções e objetos do jogador

- Cada peça: `{id_único, tipo_de_peça, posição, rotação, vida, dados_extras}` guardada na célula onde está o centro da peça.
- Peças são cenas leves (malha + colisor simples). Baú guarda inventário em `dados_extras`.
- Posicionamento: prévia fantasma segue a mira (RayCast3D), `ShapeCast3D` verifica colisão, cor verde/vermelha, rotação livre e encaixe opcional (liga/desliga) — nunca obrigatório.
- Estabilidade estrutural: fica para depois do MVP; o formato já reserva o campo `suporte`.

### 2.6 Animais

- **População virtual por célula:** cada célula sabe "tem 3 coelhos e 1 veado", sem nós na cena.
- **AnimalDirector** materializa animais só perto do jogador (~150 m), escolhendo pontos fora do campo de visão ou atrás de relevo, para ninguém "aparecer do nada".
- IA em três níveis: completa até ~80 m (percepção, navegação, estados Idle/Wander/Detect/Flee/Chase/Attack/Dead); simplificada até ~150 m (anda em linha, atualiza poucas vezes por segundo); fora disso volta a ser número na célula.
- Navegação: começar com movimento direcionado + raycast no chão (barato). NavigationServer só se o teste mostrar necessidade — navmesh em 26 km² é caro.

### 2.7 Céu, tempo e clima

- `GameClock` (autoload): hora do jogo, duração do dia configurável, dia do calendário.
- `WeatherSystem`: máquina de estados com transições graduais (ensolarado → nublado → chuva), probabilidades por bioma e estação.
- Temperatura ambiente = base do bioma + altitude (−6,5 °C por km) + hora do dia + clima + vento.
- Abrigo: 6 a 8 raios curtos a partir do jogador (para cima e para os lados) dão um "fator de abrigo" de 0 a 1. Simples, previsível e fácil de explicar ao jogador.

## 3. Módulos e comunicação

```
autoloads/  EventBus, GameClock, SaveManager, WorldStreamer, Registry, Settings
player/     movimento, câmera, mira/interação
survival/   SurvivalStats (saúde, fome, sede, energia, temperatura), efeitos (sangramento, hipotermia)
inventory/  Inventory (dados), InventoryUI (só mostra)
crafting/   CraftingSystem lê RecipeData
building/   BuildPlacer, BuildPiece
world/      WorldStreamer, Cell, ResourceNode, WorldBaker (ferramenta do editor)
animals/    AnimalDirector, AnimalBrain, AnimalData
weather/    WeatherSystem, AmbientTemperature
save/       SaveManager, migrações
```

- Regras: a interface só escuta sinais, nunca altera dados direto. Sistemas de jogo não conhecem a interface.
- `Registry` carrega todos os `ItemData`, `RecipeData`, `BuildPieceData`, `AnimalData`, `BiomeData` de `data/` e entrega por id (texto, ex.: `"wood_log"`).
- Itens e receitas são `Resource` editáveis no inspetor do Godot. Adicionar conteúdo = criar arquivo `.tres`, sem tocar em código.

## 4. Save

```
user://saves/slot_1/
  meta.json          versão do save, versão do jogo, data, tempo jogado
  player.json        posição, rotação, atributos, inventário, equipamento
  world.json         hora, clima, flags globais
  cells/c_X_Y.json   delta de cada célula que mudou (só as sujas são regravadas)
user://saves/slot_1.bak/   cópia do save anterior
```

- Escrita segura: grava em arquivo temporário, confere, renomeia. Se o jogo cair no meio, o save antigo continua inteiro.
- Autosave periódico + ao dormir + manual. Backup da versão anterior sempre.
- `save_version` + lista de migrações (`migrate_1_to_2`, ...). Save velho nunca é apagado por atualização.
- JSON foi escolhido por ser legível e fácil de depurar. Se ficar grande, troca-se por binário só nos arquivos de célula. **[PROVAR]** tempo de save com 64 células alteradas.

## 5. Renderização e hardware

- Máquina atual informada (a confirmar): i5-4440, 16 GB DDR3, Radeon R7 240. É uma placa de entrada de 2014; ela define o "PC modesto" mínimo.
- **[PROVAR]** dois caminhos na Fase 0, com a mesma cena:
  - **Forward+ (Vulkan) no mínimo:** visual mais rico (neblina volumétrica, mais luzes), mais pesado.
  - **Compatibility (OpenGL):** bem mais leve, suportado pelo Terrain3D desde a 1.0, mas com menos efeitos.
- Decisão de visual por medida, não por gosto. Os dois podem virar predefinições ("Qualidade" e "Desempenho") se ambos funcionarem.
- Começar sem: SDFGI, SSIL, sombras de todas as luzes, volumétrico. Ligar um por vez medindo.

## 6. Pipeline do mapa-mestre

1. Mapa-mestre em imagens 5120 × 5120 (ou 2560): altura, biomas, rios/lagos, trilhas, pontos de interesse, zonas de construção, zonas perigosas.
2. Relevo: Blender 5.2 (A.N.T. Landscape + nós de geometria / erosão) e retoque no Krita. Exporta heightmap EXR/R16, que o Terrain3D importa.
3. **World Baker** (script de editor do Godot): lê as imagens, aplica regras por bioma e semente fixa, grava `world/cells/*.tres`.
4. Pontos de interesse são feitos à mão e entram por cima do que foi gerado.

Ferramentas de terreno com licença não comercial (versões grátis de Gaea, World Machine) ficam fora.

## 7. Riscos

| # | Risco | Chance | Impacto | Mitigação |
|---|---|---|---|---|
| 1 | R7 240 não aguentar 3D aberto com vegetação | Alta | Alto | Prova na Fase 0; renderer Compatibility; densidade e distância ajustáveis |
| 2 | Terrain3D sem streaming de regiões em tempo de jogo | Média | Médio | Plano A: tudo carregado (≤ 300 MB); medir |
| 3 | Engasgo ao cruzar células | Média | Alto | Carga em thread + orçamento por quadro; teste a 60 m/s |
| 4 | Ids de objetos mudarem e corromperem saves | Média | Alto | Ids estáveis + migrações + baker determinístico |
| 5 | 26 km² vazios ou repetitivos | Alta | Alto | Mapa-mestre antes de produzir; conteúdo cresce região por região |
| 6 | Escopo grande para 1 pessoa + IA | Alta | Alto | Roadmap com portões; nada de sistema novo sem o anterior validado |
| 7 | Plugin parar de ser mantido | Baixa | Médio | MIT, código aberto, versão travada |
| 8 | Assets sem licença comercial | Média | Alto | ASSET_LICENSES.md obrigatório, CC0 primeiro |

## 7.1 Descobertas da Fase 0 (06/12/2026)

- **Terrain3D carrega e descarrega regiões em jogo:** a API 1.1.0 tem `Terrain3DData.load_region()` e `remove_region()` (lista completa em `docs/terrain3d_api_1.1.0.txt`). O risco 2 cai. Mesmo assim, o mapa inteiro carregado custou só 404 MB de RAM e 579 MB de VRAM, então o Plano A (tudo carregado) continua valendo.
- **`region_size` só vale depois que o Terrain3D entra na árvore de cena:** usar `change_region_size()` depois do `add_child`.
- **Trocar `data_directory` de um Terrain3D já carregado derruba o jogo** (erro dentro do plugin). Para trocar de mapa: criar um nó novo já com a pasta certa.
- **Autoshader:** o "overlay" cobre o chão plano e a "base" aparece nas encostas. Configuração atual: base = rocha (1), overlay = grama (0).
- **Montar uma célula de uma vez leva 4–12 ms** na i5-4440. Por isso `CellRuntime.build_until()` monta em passos (1 pedaço de 64 m por vez, colisão em lotes de 64).
- **Colisão direto no PhysicsServer** (um corpo por célula, formas compartilhadas por tipo) funcionou bem: 10/10 nos testes de ida e volta.
- **Web:** Godot 4.7.2 exporta para navegador sem threads e com GDExtension (o Terrain3D tem `.wasm` próprio). Roda no GitHub Pages com Compatibility.
- **Godot em modo autocontido:** o arquivo `._sc_` ao lado do executável faz o Godot guardar configurações e modelos de exportação em `C:\Stack\apps\Godot\editor_data`, e não no AppData.

## 8. O que mudou em relação ao documento-mestre (e por quê)

| Mudança | Benefício | Desvantagem |
|---|---|---|
| 5.120 m em vez de 5.000 m | Bate com o tamanho de região do Terrain3D | +1 km² de área |
| Células de 256 m em vez de 250 m | Potência de 2, contas exatas | Nenhuma prática |
| Árvores interativas fora do instanciador do Terrain3D | Colisão e remoção individual | Mais código nosso |
| Navegação simples antes de navmesh | Barato em mapa grande | Animais podem errar caminho em relevo difícil |
| Fase 0 "Prova de Arquitetura" antes de tudo | Descobrir problema com 4 regiões, não com 25 | Atrasa o primeiro "jogo jogável" em ~1 etapa |
| Projeto Godot na raiz da pasta (como no documento) | Mantém a estrutura original | — |

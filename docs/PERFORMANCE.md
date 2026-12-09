# WILDHAVEN — Desempenho

Toda medida tem: data, máquina, versão, cena, renderizador, resolução e o que estava ligado.
Os arquivos brutos de cada teste ficam em `benchmarks/*.json` (gerados por `--bench=...`).

## Máquina de referência
| Peça | Valor | Confirmado? |
|---|---|---|
| CPU | Intel i5-4440 (4 núcleos, 3,1 GHz) | pela memória, não pelo usuário |
| RAM | 16 GB DDR3 dual channel | pela memória |
| Vídeo | AMD Radeon R7 240 ("R7 200 Series", Vulkan 1.2.133, driver D3D11 27.20.1034.6) | **sim, lido pelo Godot** |
| Windows | 10 Pro 19045 | sim |

## Metas (portão da Fase 0)
| Item | Meta |
|---|---|
| FPS médio | ≥ 30 |
| 1% mínimo | ≥ 20 |
| Pior quadro ao cruzar células a 60 m/s | ≤ 50 ms |
| RAM | < 3 GB |
| VRAM | < 1,5 GB |
| Save com células alteradas | < 200 ms ou sem travar |

## Como o teste "rota" funciona
1. **Parado** 20 s girando a câmera no meio da floresta (célula 2,2).
2. **Andando** 30 s a 6 m/s, câmera a 1,7 m do chão.
3. **Voo** a 60 m/s, 30 m acima do chão, cruzando o terreno inteiro em 4 trechos (diagonais e bordas).

Cena: cones de 12 m com 24 lados (≈ 600 triângulos, mais pesado que uma árvore low-poly real), pedras e arbustos esféricos, 21.271 objetos em 64 células, sol com sombra (2 cascatas, 120 m), neblina, céu procedural. Sem grama ainda.

## Registro de medições
| Data | Cena | Renderizador | Resolução | Fase | FPS méd. | 1% mín. | Pior quadro | Quadros > 50 ms | RAM* | VRAM |
|---|---|---|---|---|---|---|---|---|---|---|
| 06/12/2026 | 2×2 regiões | Forward+ (Vulkan) | 1280×720 | parado | 56,6 | 49,1 | 146 ms** | 1 | 123 MB | 261 MB |
| 06/12/2026 | 2×2 regiões | Forward+ (Vulkan) | 1280×720 | andando | 46,1 | 41,3 | 24,5 ms | 0 | | |
| 06/12/2026 | 2×2 regiões | Forward+ (Vulkan) | 1280×720 | voo 8,2 km | 47,3 | 36,3 | 46,6 ms | 0 | | |
| 06/12/2026 | 2×2 regiões | Compatibility (ANGLE/D3D11) | 1280×720 | parado | 71,8 | 60,0 | 128 ms** | 1 | 107 MB | 86 MB |
| 06/12/2026 | 2×2 regiões | Compatibility (ANGLE/D3D11) | 1280×720 | andando | 54,6 | 47,1 | 21,3 ms | 0 | | |
| 06/12/2026 | 2×2 regiões | Compatibility (ANGLE/D3D11) | 1280×720 | voo 8,2 km | 56,5 | 43,6 | 41,4 ms | 0 | | |
| 06/12/2026 | **5×5 regiões (mapa inteiro)** | Forward+ (Vulkan) | 1280×720 | parado | 56,5 | 49,1 | 136 ms** | 1 | **404 MB** | **579 MB** |
| 06/12/2026 | 5×5 regiões | Forward+ (Vulkan) | 1280×720 | andando | 45,5 | 40,5 | 25,0 ms | 0 | | |
| 06/12/2026 | 5×5 regiões | Forward+ (Vulkan) | 1280×720 | voo 22,1 km | 39,5 | 32,6 | **77,8 ms** | **1 de 14.573** | | |

| **07/12/2026 (2ª rodada)** | 2×2 + floresta distante | Forward+ | 1280×720 | parado | 56,6 | 49,1 | 20,4 ms | 0 | 128 MB | 263 MB |
| 07/12/2026 | 2×2 + floresta distante | Forward+ | 1280×720 | andando | 45,6 | 40,0 | 25,0 ms | 0 | | |
| 07/12/2026 | 2×2 + floresta distante | Forward+ | 1280×720 | voo 8,2 km | 44,7 | 32,7 | 31,1 ms | 0 | | |
| 07/12/2026 | 2×2 + floresta distante | Compatibility | 1280×720 | parado | 70,6 | 60,0 | 17,0 ms | 0 | 110 MB | 91 MB |
| 07/12/2026 | 2×2 + floresta distante | Compatibility | 1280×720 | andando | 52,6 | 45,0 | 22,5 ms | 0 | | |
| 07/12/2026 | 2×2 + floresta distante | Compatibility | 1280×720 | voo 8,2 km | 53,0 | 38,8 | 30,4 ms | 0 | | |
| 07/12/2026 | 5×5 + floresta distante | Forward+ | 1280×720 | voo 22,1 km | 39,3 | 32,3 | 33,3 ms | 0 | 408 MB | 580 MB |

**Sobre os picos da 1ª rodada:** o de ~140 ms no início vinha da própria captura de tela do teste (ler a imagem da GPU trava) e o de 78–92 ms vinha do teletransporte do teste antes do voo. Na 2ª rodada o teste espera 10 quadros depois dessas ações e **nenhum quadro passou de 50 ms**. O pico real de compilação de shaders agora acontece atrás da tela de carregamento.

\* RAM = memória estática do Godot (`MEMORY_STATIC`), não o processo inteiro. O processo real é maior (driver, executável); medir pelo Gerenciador de Tarefas numa próxima rodada.
\** Pico único nos primeiros segundos: compilação de shaders. Não acontece durante o jogo; resolver com pré-aquecimento de shaders antes de esconder a tela de carregamento.

## Streaming (WorldStreamer)
| Medida | Valor | Observação |
|---|---|---|
| Montagem de uma célula inteira, de uma vez | 4–12 ms | por isso foi dividida em passos |
| Maior passo de montagem (após dividir) | 3,7 ms | meta 2 ms; aceitável por enquanto |
| Varredura de células | 5,6 ms → 0,7 ms | causa: perguntar ao disco se cada arquivo existe; corrigido com cache (07/12) |
| Maior trabalho do streamer num quadro | 5–6 ms | ainda acima dos 2 ms; vem de um passo de montagem (um pedaço de 64 m ou uma célula distante inteira). Próximo passo: montar a MultiMesh por buffer em vez de instância por instância |
| Células carregadas em volta do jogador | 9 completas + 12 visuais | |
| Save de 1 célula alterada + jogador | 30–55 ms (com cópia de segurança) | dentro da meta |

## Persistência
| Data | Teste | Resultado |
|---|---|---|
| 06/12/2026 | `persist`: cortar 3 árvores, pegar 2 pedras e 1 arbusto, pôr 2 caixas; 10 idas e voltas de 1,8 km com a célula descarregando | **10/10 sem erro** |
| 06/12/2026 | `persist_check`: fechar o jogo, abrir, conferir tudo e os itens do jogador | **passou** |

## Conclusão do portão da Fase 0
- Desempenho, memória e persistência: **aprovados** nos dois renderizadores, inclusive com o mapa inteiro de 25 regiões carregado.
- Resolvido em 07/12: picos (eram do teste), varredura lenta do streamer, pico de shaders (tela de carregamento), árvores sumindo ao longe (nível "distante" até ~2 km).
- Pendente:
  1. Passos de montagem de 4–6 ms (meta 2 ms).
  2. Medir a RAM do processo inteiro (Gerenciador de Tarefas), não só a do Godot.
  3. Teste de save com 64 células alteradas.
- Ainda não testado: navegador de outras máquinas, notebook, e uma pessoa jogando de verdade.

## Predefinições gráficas propostas
| Opção | Desempenho | Qualidade |
|---|---|---|
| Renderizador | Compatibility (≈ 20% mais rápido na R7 240, 1/3 da VRAM) | Forward+ |
| Resolução de render | 720p | 1080p |
| Sombras do sol | 2 cascatas, 120 m | 4 cascatas, 300 m |
| Árvores com detalhe | 120 m | 250 m |
| Neblina | por distância | volumétrica (só Forward+) |

## 08/12/2026 — Fase 1 (jogador novo), R7 240, 720p, Forward+
| Trecho | FPS médio | 1% baixo | Quadros > 50 ms |
|---|---|---|---|
| Parado | 55,4 | 48,0 | 0 |
| Andando | 45,6 | 40,5 | 0 |
| Voo | 45,1 | 32,7 | 0 |

Igual à Fase 0: o jogador novo não pesou. `--bench=movimento`: 14 de 14 verificações.

## 08/12/2026 (noite) — Fase 2, visual novo, R7 240, 720p, Forward+
Árvores, pedras, arbustos e samambaias do pacote CC0 (4 níveis de detalhe, impostor de longe), folhagem com vento, grama em tufos, neblina, brilho e SSAO.
Direção do usuário: **o jogo pode ser pesado** (instalado em PCs melhores). A R7 240 é a máquina mínima de teste.

| Qualidade | Parado | Andando (média / 1% baixo) | Voo 60 m/s (média / quadros > 50 ms) | VRAM |
|---|---|---|---|---|
| Média, sem grama | 34,7 | 34,0 / 21,7 | 28,9 / 441 | 476 MB |
| Alta, sem grama | 26,6 | 25,9 / 19,7 | 16,6 / 3.367 | 521 MB |
| Média, com grama | 33,1 | 32,5 / 21,2 | 27,9 / 483 | 477 MB |
| Alta, com grama e FXAA | 22,0 | 22,1 / 17,1 | 14,8 / 3.761 | 488 MB |

Notas:
- Antes dos impostores: 9 milhões de triângulos e 3–8 FPS. Com impostores e o nível intermediário: ~0,5 milhão.
- O voo (ferramenta de teste, 60 m/s) monta muitas células por segundo; andando não há quadro acima de 50 ms na Média.
- MSAA deixava blocos pretos na tela nesta placa: trocado por FXAA.
- Qualidade padrão no primeiro uso: **Média** (o jogador sobe no menu Esc). Recomendação para a R7 240: Média. Alta e Ultra são para placas melhores (a medir quando houver outra máquina).

## 09/12/2026 — Grama densa, céu pintado, FSR, R7 240, janela 1280x720, Forward+
Grama ~4x mais densa (dois anéis: tufo cheio perto, tufo leve longe), vento em rajadas, céu pintado, luz azulada.
Render em escala com FSR 1: Baixo 67%, Médio 85%, Alto e Ultra 100%. Neblina volumétrica no Alto e Ultra.

| Qualidade | Parado | Andando (média / 1% baixo) | Triângulos | VRAM |
|---|---|---|---|---|
| Média (85% + FSR) | 31,6 | 29,8 / 20,5 | ~0,6 mi | 419 MB |
| Alta, com volumétrica | 18,9 | 18,2 / 14,7 | ~0,9 mi | 431 MB |
| Alta, sem volumétrica | 19,7 | 18,9 / 15,1 | ~0,9 mi | 431 MB |

Notas:
- Média ficou quase igual à de 08/12 (32,5 andando) com muito mais grama: o FSR pagou a grama.
- Neblina volumétrica custa ~2 ms nesta placa.
- Alta caiu de 22 para 18 FPS pela grama mais densa (850 tufos de 14 folhas por ladrilho perto). Alta é para placas melhores.

## 09/12/2026 (tarde) — Perfil por partes e otimização, R7 240, janela 1280x720, Forward+
Novo teste `--bench=perfil` (tempo da placa de vídeo por parte, desligando uma coisa por vez). Achados e correções em `PESQUISA_VISUAL.md`.
Mundo regerado: 539 mil objetos (floresta ~1,6x mais densa), flores, trevos, pedrinhas e cogumelos junto da grama.

Tempo da placa na vista da floresta (Média): 161 ms → 31 ms. Maiores ganhos: texturas com mipmaps e compressão (−25 ms), sombra por versão simples das árvores (−100 ms).

| Qualidade | Parado | Andando (média / 1% baixo) | Voo 60 m/s (média / 1% baixo) |
|---|---|---|---|
| Baixo (padrão) | 71,5 | 65,8 / 60,0 | 66,0 / 48,0 |
| Média | 41,4 | 38,1 / 35,2 | 47,4 / 38,2 |

Medido com `--sem-limite`. No jogo normal há limite de 60 FPS (opção no menu Esc) e 15 FPS fora de foco.

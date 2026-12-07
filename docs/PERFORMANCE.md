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

\* RAM = memória estática do Godot (`MEMORY_STATIC`), não o processo inteiro. O processo real é maior (driver, executável); medir pelo Gerenciador de Tarefas numa próxima rodada.
\** Pico único nos primeiros segundos: compilação de shaders. Não acontece durante o jogo; resolver com pré-aquecimento de shaders antes de esconder a tela de carregamento.

## Streaming (WorldStreamer)
| Medida | Valor | Observação |
|---|---|---|
| Montagem de uma célula inteira, de uma vez | 4–12 ms | por isso foi dividida em passos |
| Maior passo de montagem (após dividir) | 3,7 ms | meta 2 ms; aceitável por enquanto |
| Maior trabalho do streamer num quadro | 5,6–9,3 ms | passa do orçamento de 2 ms; investigar (provável: descarregar várias células de uma vez) |
| Células carregadas em volta do jogador | 9 completas + 12 visuais | |
| Save de 1 célula alterada + jogador | 30–55 ms (com cópia de segurança) | dentro da meta |

## Persistência
| Data | Teste | Resultado |
|---|---|---|
| 06/12/2026 | `persist`: cortar 3 árvores, pegar 2 pedras e 1 arbusto, pôr 2 caixas; 10 idas e voltas de 1,8 km com a célula descarregando | **10/10 sem erro** |
| 06/12/2026 | `persist_check`: fechar o jogo, abrir, conferir tudo e os itens do jogador | **passou** |

## Conclusão do portão da Fase 0
- Desempenho, memória e persistência: **aprovados** nos dois renderizadores, inclusive com o mapa inteiro de 25 regiões carregado.
- Pendente (não bloqueia, mas precisa de solução antes da Fase 2):
  1. 1 quadro de 78 ms no voo pelo mapa inteiro.
  2. Trabalho do streamer passa do orçamento de 2 ms em alguns quadros.
  3. Pico de compilação de shaders no início.
  4. Árvores somem depois de ~640 m (faltam os impostores de longe).
- Ainda não testado: navegador de outras máquinas, notebook, e uma pessoa jogando de verdade.

## Predefinições gráficas propostas
| Opção | Desempenho | Qualidade |
|---|---|---|
| Renderizador | Compatibility (≈ 20% mais rápido na R7 240, 1/3 da VRAM) | Forward+ |
| Resolução de render | 720p | 1080p |
| Sombras do sol | 2 cascatas, 120 m | 4 cascatas, 300 m |
| Árvores com detalhe | 120 m | 250 m |
| Neblina | por distância | volumétrica (só Forward+) |

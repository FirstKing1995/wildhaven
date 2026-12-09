# WILDHAVEN — Roadmap

Atualizado em 06/12/2026. Cada fase termina num **portão**: só se avança quando o critério foi visto rodando no Godot, no PC do usuário.

Princípio: a arquitetura nasce pronta para 26 km², o conteúdo cresce uma região por vez.

---

## Fase 0 — Prova de Arquitetura (4 regiões)  ← PORTÃO APROVADO EM 06/12/2026 (ver PERFORMANCE.md)

Status: entregas 1–9 feitas. Jogável em https://firstking1995.github.io/wildhaven/
Pendências antes da Fase 2: passos de montagem de 4–6 ms (meta 2), save com 64 células, RAM do processo,
teste humano dos controles. Versão Windows: release v0.0.1-fase0 no GitHub.

Objetivo: provar carregamento, desempenho e persistência antes de existir qualquer sistema de jogo. Tudo com cubos, cilindros e cápsulas — zero arte.

Entregas:
1. Godot 4.7.2 portátil em `C:\Stack\apps\Godot` + projeto na raiz + Git local.
2. Terrain3D 1.1.0 instalado; terreno de teste 2 × 2 regiões (2.048 × 2.048 m) com relevo gerado e 2 texturas.
3. Mapa sintético de 25 regiões (5.120 m, relevo por ruído) só para medir memória do terreno inteiro.
4. World Baker mínimo: gera 64 células com ~300 "árvores" (cilindros), ~100 "pedras" e ~50 "arbustos" cada (~29 mil objetos).
5. WorldStreamer: carrega/descarrega células por distância, em thread, com orçamento por quadro e histerese.
6. Jogador cápsula (andar/correr) + câmera livre rápida de depuração (60 m/s).
7. Persistência mínima: cortar árvore, pegar pedra, colocar caixa → ir a 1,5 km → voltar → tudo igual. Fechar o jogo → abrir → tudo igual.
8. Painel de depuração na tela: FPS, tempo de quadro, células carregadas, objetos ativos, RAM, VRAM, draw calls.
9. Teste dos dois renderizadores (Forward+ e Compatibility) com a mesma cena.

Portão (preencher em `PERFORMANCE.md`):
- [x] Média ≥ 30 FPS e 1% mínimo ≥ 20 FPS andando e correndo, na resolução escolhida (45–56 / 40–47, 720p)
- [x] Nenhum quadro acima de 50 ms ao cruzar células voando a 60 m/s (2ª rodada: pior 31 ms no 2×2 e 33 ms no mapa inteiro)
- [x] RAM do jogo < 3 GB; VRAM < 1,5 GB (mapa de 25 regiões: 404 MB / 579 MB)
- [x] Persistência: 10 de 10 testes de ida e volta sem erro; save/load sem perda
- [~] Salvar com 64 células alteradas em < 200 ms (medido com 1 célula: 30–55 ms; falta o teste com 64)

Se o portão falhar: ajustar (vertex_spacing, densidade, distâncias, renderizador, tamanho de célula) e repetir. Só então seguir.

## Fase 1 — Personagem e controle
Movimento completo (andar, correr, agachar, pular, rampas, degraus), câmera em primeira pessoa confortável, opções de balanço de câmera, sons de passo por superfície (placeholder). Portão: andar 10 minutos sem desconforto nem travamento em quina.

**PORTÃO APROVADO EM 08/12/2026** (o usuário testou e mandou seguir).
- [x] Andar 4 m/s, correr 7, agachado 2, com aceleração (sem arranque seco)
- [x] Pulo de 1,1 m com tolerância de borda (0,12 s) e pulo antecipado (0,12 s)
- [x] Agachar (C, ou Ctrl fora do navegador); não levanta embaixo de teto
- [x] Degraus até 0,42 m; rampas até 46°; encosta mais íngreme não sobe
- [x] Câmera: balanço ajustável, suavização no degrau, mergulho ao aterrissar, visão mais aberta ao correr
- [x] Menu de pausa (Esc) com sensibilidade, FOV, balanço, volume, inverter, agachar/correr alternando
- [x] Passos por superfície (grama, rocha, madeira) com sons provisórios gerados por código
- [x] Teste automático `--bench=movimento`: 14 de 14
- [x] Teste humano (usuário, 08/12)

## Fase 2 — Mapa-mestre e primeira região de verdade
Imagens do mapa-mestre (relevo, biomas, rios, trilhas, pontos de interesse) para os 26 km²; produção real da região inicial (floresta temperada + campo). Portão: uma caminhada de 15 minutos na região inicial com pelo menos 3 descobertas.
+ Descobertas e bússola discreta, mirantes (`MECANICAS_INSPIRADAS.md` itens 1 e 2).
+ Visual novo (08/12): pacote CC0 de natureza, impostores, folhagem com vento, grama em tufos, luz e neblina, qualidade gráfica Baixo–Ultra (`DIRECAO_DE_ARTE.md`).

Situação em 08/12/2026: mapa 5 × 5 km com lagos, rios, cachoeira, trilhas e 12 lugares; descobertas, mirantes e bússola funcionando (teste `descobertas` 4/4). Falta: caminhada humana de 15 minutos (portão), peças únicas por IA (cabana, torre, acampamento) e a versão Windows publicada.

## Fase 3 — Interação e coleta
Mira, prompt de interação, coleta de galhos, pedras, fibras, frutas; derrubar árvore com toco; regeneração fora da vista.
+ Ofícios por uso (Lenhador, Coletor) e leitura de bilhetes (itens 3 e 4).

## Fase 4 — Inventário
Slots, pilhas, peso com penalidade gradual (nunca "não anda"), baús, transferência rápida, ordenar, filtrar, buscar, "depositar iguais".

## Fase 5 — Sobrevivência
Saúde, fome, sede, energia, temperatura; HUD que explica a causa de cada perda; descanso/sono.
+ Fome reduz fôlego, cama melhor que chão, esperar (itens 5 e 10).

## Fase 6 — Crafting
Receitas como dados, bancada, mostrar o que falta, fabricar puxando de baús próximos.
+ Melhorar ferramentas na bancada; provar ingredientes e caderno de campo (itens 9 e 6).

## Fase 7 — Construção
Prévia, rotação, encaixe opcional, custo visível antes de colocar, desmontar devolvendo material, persistência por célula.
+ Objetos soltos e decoração (item 8).

## Fase 8 — Clima e tempo
Ciclo de dia, sol, noite, chuva, neblina, vento, temperatura ambiente, abrigo.

## Fase 9 — Animais
Coelho, veado, lobo; população virtual; IA por distância; caça.
+ Furtividade com indicador de percepção e vento (item 7).

## Fase 10 — Fogueira e alimentação
Combustível, calor, cozinhar, ferver água, luz.
+ Pratos com efeitos, combinando ingredientes (item 6).

## Fase 11 — Save avançado
Migrações, recuperação de arquivo corrompido, autosave, slots.

## Fase 12 — Conteúdo
Segundo bioma, pontos de interesse, ruínas, cabanas, mais recursos. Uma região por vez.

## Fase 13 — Polimento
Áudio, animações, interface, otimização, dificuldade.

---

## MVP (validação do núcleo)
1 personagem · 1 região grande · 2 biomas · 2 espécies · 10 recursos · 4 ferramentas · 8 receitas · 8 peças · bancada · fogueira · 3 climas · 5 atributos · dia e noite · save/load.

## Depois do MVP
Pesca, agricultura, domesticação, cavernas, neve e tempestade, mais regiões até completar os 25 km².

## Dívidas e alertas permanentes
- Ids estáveis de objetos do mundo: qualquer mudança nos dados base exige migração de save.
- Toda dependência nova (plugin, asset) passa por licença e por teste antes de entrar.

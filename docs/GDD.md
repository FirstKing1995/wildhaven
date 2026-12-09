# WILDHAVEN — Game Design Document

Resumo fiel do documento-mestre v2.0 (dezembro de 2026), escrito pelo usuário. Em caso de dúvida, a visão original vale. Mudanças técnicas propostas estão em `ARCHITECTURE.md` §8.

> **WILDHAVEN: sobreviva à natureza. Construa seu lugar nela.**
> "Eu posso ir até aquela montanha. Posso construir uma casa naquele lago. Posso viver aqui."

## Ficha
Sobrevivência · mundo aberto · sandbox · construção. PC Windows, single-player, primeira pessoa. Godot 4 + GDScript, Blender. Orçamento de software e assets: R$ 0 sempre que possível.

## Fantasia central
Chegar quase sem nada a um território selvagem e, aos poucos, transformá-lo em lar. Uma noite fria é perigo real; achar água limpa é conquista; o primeiro abrigo é progresso. Sem missões obrigatórias: a evolução é orgânica.

## Pilares
1. Liberdade de exploração · 2. Sobrevivência com consequências · 3. Construção livre e intuitiva · 4. Mundo natural convincente · 5. Progressão por descoberta · 6. Atmosfera e imersão · 7. Personalização · 8. Respeito ao tempo do jogador.

## Referências (o que aprender, nunca copiar)
Skyrim (escala, horizontes, descobertas) · The Long Dark (clima, isolamento, abrigo) · Minecraft (coleta, crafting, liberdade) · Valheim (construção modular, conquista de território) · Green Hell (corpo, ferimentos, plantas). Identidade visual própria: **realismo estilizado** de custo acessível.

## Mundo
- Meta ~25 km² contínuos, regiões de ~1 km², blocos de carga de ~250 m. Carregamento invisível, nada se perde ao descarregar.
- Biomas: floresta temperada, coníferas, montanhas, lagos e rios, campos, pântano, cavernas. Arquitetura permite adicionar sem reescrever.
- Pontos de interesse: lagos isolados, cachoeiras, ruínas, cabanas abandonadas, trilhas, cavernas, acampamentos antigos, mirantes, matas densas, lugares de difícil acesso. Sem interface cheia de marcadores.
- Qualidade acima de área: mapa-mestre (altitudes, biomas, rios, trilhas, interesse, construção, perigo, rotas) existe antes da produção em massa.

## Personagem
Primeira pessoa. Andar, correr, agachar, pular, rampas, degraus; natação depois; carga só se for divertido. Mãos, ferramentas, portas, baús, passos por superfície, reação ao frio e ao cansaço. Opções para reduzir balanço e tremor de câmera.

## Sobrevivência
Cinco atributos: **saúde, fome, sede, energia, temperatura corporal**. Temperatura é o sistema mais importante (ambiente, vento, chuva, neve, roupas, abrigo, fogueira, sol, hora). Ferimentos e doenças: leve, sangramento, infecção, hipotermia, água contaminada, exaustão — tratados com itens. Regra: claro para o jogador, nunca punição imprevisível.

## Clima e tempo
Amanhecer, dia, entardecer, noite, duração configurável. Clima inicial: sol, nublado, chuva, neblina, vento; depois neve e tempestade. O clima muda temperatura, visão, som, terreno, animais, atividades e a necessidade de abrigo.

## Recursos e coleta
Galhos, troncos, madeira, pedras, fibras, folhas, plantas, frutas, cogumelos, água, carne, couro, ossos. Coleta pela mira. O mundo reflete a coleta (toco, pedra some). Renováveis vs. não renováveis; regeneração nunca na frente do jogador.

## Inventário
Slots, quantidade, peso, limite, categorias, atalhos, baús. Empilhar e ordenar automático, filtros, busca, transferência rápida, quantidade necessária nas receitas. Decisões interessantes, não trabalho administrativo.

## Crafting
Receitas como dados (id, nome, descrição, recursos, quantidades, tempo, estação, resultado, categoria). Primeiras: fogueira, baú, cama improvisada, machado, lança, bancada, recipiente de água, estruturas básicas. Ferramentas: machado de pedra e de metal, lança, faca.

## Construção livre
Peças 3D independentes, não voxel: fundação, piso, parede, parede com janela, parede com porta, telhado, escada, porta, baú, fogueira, bancada. Prévia, mira, rotação, ajuste, colisão, validade, custo, confirmação. Sem encaixe rígido obrigatório. Estabilidade simples no futuro. Desmontar devolve material. Tudo salvo por região.

## Fogueira e abrigo
Fogueira aquece, cozinha, purifica água, ilumina, afasta alguns animais; consome combustível. Abrigo protege de chuva, vento e frio sem simular cada fresta.

## Animais
Coelho, veado, lobo. Estados Idle, Wander, Detect, Flee, Chase, Attack, Dead. IA completa só perto. Caça dá carne, couro, ossos — mas não é a única forma de comer.

## Progressão
Por materiais, ferramentas, regiões, aprendizado, locais especiais, melhoria da casa. Começa vulnerável; a natureza nunca fica inofensiva.

## Direção de arte
Realismo estilizado: composição, luz, silhueta, materiais, vegetação variada, distância, neblina, som. Low/mid-poly otimizado, materiais reutilizáveis, LOD. Luz natural, fogueira, noites escuras.

## Mecânicas inspiradas (adicionadas em 08/12/2026)
A pedido do usuário. Detalhes e fontes em `MECANICAS_INSPIRADAS.md`.
- Descobertas e bússola discreta, mirantes.
- Ofícios que melhoram com o uso. Sem nível geral, e o mundo não escala com o jogador.
- Bilhetes e diários que contam histórias e ensinam receitas.
- Fome tira fôlego, não vida; a cama descansa melhor que o chão.
- Provar ingredientes para descobrir efeitos; caderno de campo.
- Caça com furtividade e vento; objetos soltos para decorar; ferramentas melhoradas na bancada; esperar o tempo passar.

## MVP
1 personagem · 1 região grande · 2 biomas · 2 espécies · 10 recursos · 4 ferramentas · 8 receitas · 8 peças · bancada · fogueira · 3 climas · 5 atributos · dia e noite · save/load.

## Critérios de qualidade
Exploração (curiosidade, lugares memoráveis, personalidade), Sobrevivência (sentido, riscos claros, justiça), Construção (fácil, livre, persistente), Imersão (vivo, clima, som, tempo), Desempenho (PC modesto, carga eficiente, memória), Experiência (respeito ao tempo, inventário prático, interface clara).

## Economia
Software e assets grátis, plugins abertos, código próprio, nada de assinatura extra. Steam só quando houver versão jogável e decisão de lançamento.

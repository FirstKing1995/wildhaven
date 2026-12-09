# WILDHAVEN — Pesquisa: bonito e leve

Primeira rodada: 09/12/2026. Pedido do usuário: "otimizar, boas práticas, mais grama, melhor iluminação, usar o que a comunidade fez em mods de Minecraft e Skyrim, leve mas bonito".
Referências visuais novas: 3 imagens no estilo pintado (trilha com pinheiros e rocha, vale com rio, vila de outono). Elas confirmam a `DIRECAO_DE_ARTE.md`: verde vivo, sombra azulada, sol quente e baixo, neblina que deixa o fundo lilás.

Regra: só copiamos **ideias técnicas**, nunca código, arte ou nomes de mods e jogos.

---

## O que cada comunidade ensina

| De onde | Técnica | Como entrou no WILDHAVEN | Custo medido |
|---|---|---|---|
| Ghost of Tsushima (palestra GDC 2021 sobre grama procedural) | Folhas geradas por código, agrupadas em "touceiras" por ruído (altura e cor variam por mancha) | `GrassField`: ruído decide onde a grama é alta e verde e onde é baixa e seca | já incluso nos números abaixo |
| Ghost of Tsushima, Breath of the Wild | Rajadas de vento que andam pelo campo como ondas; a ponta clareia ao dobrar | `grama.gdshader` e `folhagem.gdshader` usam o mesmo vento global (`wh_wind`) | só conta no shader |
| Mods de grama do Skyrim (Grass Lighting, "Complex Grass") | Folha plana com normal "arredondada" para ganhar volume na luz | normal de cada lado da folha aponta para fora e é misturada com "para cima" | zero |
| Skyrim: cache de grama + "grass LOD" do DynDOLOD | Grama longe é mais simples; o chão tem a mesma cor da grama para a borda sumir | dois anéis: perto tufo cheio (14 folhas), longe tufo leve (6 folhas, maior); longe a cor funde com a do chão antes de encolher | o anel leve permite ~4x mais grama pelo mesmo FPS |
| Skyrim Upscaler, AMD FSR | Desenhar o 3D menor e ampliar com nitidez | `RENDER_SCALE` por qualidade: Baixo 67%, Médio 85%, com FSR 1 | ganha o que a grama nova gastou |
| Shaders de Minecraft (Complementary e derivados) | Céu com halo grande no sol, nuvens pintadas, neblina que pega a cor do sol, sombra colorida | `shaders/ceu.gdshader` (nuvens paradas, halo, lado do sol mais quente); luz ambiente azulada | céu não usa `TIME`, para o Godot não recalcular a luz do céu a cada quadro |
| Shaders de Minecraft e ENB (raios de sol volumétricos) | Raios de luz entre as árvores | neblina volumétrica do Godot, só Alto e Ultra, volume 64x64x48 | ~2 ms na R7 240 (Alta: 18,2 com, 18,9 sem) |
| Grama em mods de Minecraft e Skyrim | Grama que se abre quando o jogador passa | posição do jogador como variável global (`wh_player_pos`) | zero |
| Documentação do Godot 4.7 | MultiMesh em pedaços (ladrilhos) para o descarte por câmera funcionar; grama sem sombra | ladrilhos de 16 m, sombra desligada | base do sistema |

## O que ficou de fora (e por quê)

- **SDFGI (luz global em tempo real):** caro demais para a placa de teste. Rever no Ultra quando houver outra máquina.
- **Sombras de tela (screen space shadows do Community Shaders):** o Godot 4.7 não tem pronto; exigiria um `CompositorEffect` próprio. Mods relatam ~3 FPS de custo. Fica para depois.
- **FSR 2:** precisa de vetores de movimento e pesa mais que o FSR 1 em placas fracas. Testar no Ultra.
- **Nuvens que andam:** usar `TIME` no céu faz o Godot recalcular o reflexo do céu todo quadro. Opção futura: nuvens numa camada separada, fora do céu.

## Próximas ideias (não feitas)

1. Textura do chão pintada (pinceladas) para que os campos longe, sem grama, pareçam gramados (o que o Skyrim faz com a textura do terreno).
2. Flores e pedrinhas espalhadas junto com a grama (a vila de outono da referência tem muito disso).
3. Cor por estação do ano usando o mesmo vento global e uma variável de "estação".
4. Rever o pico de montagem de células no voo de teste.

## Fontes

- Godot 4.7, desempenho 3D: https://docs.godotengine.org/en/4.7/tutorials/performance/optimizing_3d_performance.html
- Godot 4.7, neblina volumétrica: https://docs.godotengine.org/en/4.7/tutorials/3d/volumetric_fog.html
- Fórum do Godot, grama com MultiMesh: https://forum.godotengine.org/t/how-do-i-make-an-optimized-grass-field-in-godot-4/133384
- GDC 2021, Procedural Grass in Ghost of Tsushima: https://gdcvault.com/play/1027214/contactUs
- Reimplementação aberta da grama no Godot: https://github.com/2Retr0/GodotGrass
- Grass Lighting (Skyrim): https://www.nexusmods.com/skyrimspecialedition/mods/86502
- Community Shaders (Skyrim): https://www.pcgamer.com/games/rpg/skyrim-special-editions-community-shaders-mod-just-hit-1-0-and-became-an-essential-graphical-overhaul
- Grass cache e DynDOLOD (Skyrim): https://nexusmods.com/skyrimspecialedition/articles/6919
- Luz volumétrica em shaders de Minecraft: https://gist.github.com/jcm2606/4e44311f0be959c713fd7ff84639efc6

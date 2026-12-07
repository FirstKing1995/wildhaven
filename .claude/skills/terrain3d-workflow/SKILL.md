---
name: terrain3d-workflow
description: Uso do plugin Terrain3D 1.1.0 no WILDHAVEN — instalação, region_size, vertex_spacing, importação de heightmap do Blender, texturas, colisão dinâmica, instanciador só para grama e limites conhecidos. Use ao instalar, configurar, importar ou depurar o terreno.
---

# Terrain3D no WILDHAVEN

Versão: **1.1.0-stable** (Godot 4.5–4.8, licença MIT). Documentação: https://terrain3d.readthedocs.io/en/stable/

## Instalação
- Baixar o zip da release oficial em `github.com/TokisanGames/Terrain3D/releases` (ou pela Asset Library dentro do Godot). Nunca de terceiros.
- Copiar `addons/terrain_3d` para a raiz do projeto, ativar em Project Settings → Plugins, reiniciar o editor.
- Registrar em `docs/ASSET_LICENSES.md` e incluir o texto MIT nos créditos.

## Configuração do projeto
- `region_size = 1024` (bate com as regiões de design). Trocar depois não tem desfazer.
- `vertex_spacing`: 1.0 (padrão) ou 2.0 se a memória não couber — decidir na Fase 0.
- `data_directory = res://world/terrain/data/`. Os arquivos de região ficam lá; versionar no Git (avaliar Git LFS se crescerem).
- Colisão: `collision_mode = Dynamic / Game`, raio inicial 64. Em `Full` a memória explode em terreno grande.
- Renderizadores: Forward+, Mobile e Compatibility suportados (Compatibility desde Terrain3D 1.0 + Godot 4.4).

## Pipeline de relevo
1. Blender 5.2 (`C:\Stack\apps\Blender`): A.N.T. Landscape ou nós de geometria; render de altura como EXR 32 bits ou PNG 16 bits, escala em metros anotada.
2. Retoques no Krita (16 bits).
3. Importar com a ferramenta de importação do Terrain3D (Importer), informando posição e escala de altura.
4. Anotar no `CHANGELOG.md` a escala usada; heightmap sem escala anotada vira bug depois.

## Consultas úteis em jogo
- `terrain.data.get_height(pos)` devolve `NAN` em buraco ou fora de região — sempre testar `is_nan()`.
- Altura sem física é útil para o World Baker e para pousar animais distantes sem colisão.
- Confirme nomes de métodos na API de 1.1.0 antes de usar; a API mudou entre 0.9 e 1.x.

## Instanciador
- Só para grama e detalhe sem interação. Ele não tem colisão, faz culling por célula de 32 m e não tem proteção contra estouro de VRAM: limitar densidade e alcance.

## Limites conhecidos (não documentados = provar)
- Carregar/descarregar regiões em tempo de jogo: não documentado. Plano A é manter as 25 regiões carregadas.
- Requisitos mínimos de GPU: não documentados. Medir na R7 240.

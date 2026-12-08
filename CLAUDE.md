# WILDHAVEN — regras do projeto

Jogo de sobrevivência em mundo aberto, primeira pessoa, single-player, PC Windows.
Godot 4 + GDScript, Blender para assets, Terrain3D para o terreno.
O documento-mestre (visão completa) está em `docs/GDD.md`. Este arquivo resume o que vale em toda sessão.

## Regra de ouro desta fase

**Nenhum sistema de gameplay é escrito antes de a Prova de Arquitetura passar** (ver `docs/ROADMAP.md`, Fase 0).
A meta de 25 km² continua; quem prova que ela é possível é um protótipo de 4 regiões (2 × 2 km), não o mapa inteiro.
É muito mais barato descobrir um problema com 4 regiões do que com 400.

## Versões travadas (conferidas em 06/12/2026)

| Ferramenta | Versão | Observação |
|---|---|---|
| Godot | 4.7.2-stable | 4.8 ainda em beta: não usar até sair estável e o Terrain3D confirmar |
| Terrain3D | 1.1.0-stable | MIT, compatível com Godot 4.5–4.8 |
| Blender | 5.2 LTS | já instalado em `C:\Stack\apps\Blender` |
| Linguagem | GDScript | sem C#, sem GDExtension própria sem necessidade comprovada |

Trocar qualquer versão exige registrar o motivo em `docs/CHANGELOG.md`.

## Como trabalhar

1. Um sistema por vez. Antes de codar: ler a documentação do Godot 4.7, listar arquivos, explicar a lógica e os riscos.
2. Scripts pequenos e com responsabilidade única. Nada de "GameManager" que faz tudo.
3. Conteúdo é dado: itens, receitas, peças, animais e biomas são `Resource` (`.tres`) em `data/`, nunca valores no código.
4. Sistemas conversam por Signals ou pelo `EventBus` (autoload). Sem referência circular entre módulos.
5. Nunca dizer que testou algo que só escreveu. "Testado" = rodou no Godot e o resultado foi visto.
6. Medidas de desempenho vão para `docs/PERFORMANCE.md` com data, máquina e cena.
7. Todo asset de terceiros entra em `docs/ASSET_LICENSES.md` antes de ser usado. Sem licença clara = não entra.
8. Atualizar `docs/CHANGELOG.md` ao fim de cada etapa.
9. Não apagar nem reescrever sistema funcionando sem explicar o motivo ao usuário.
10. Explicar tudo em português simples: o usuário é designer, não programador.

## Regras herdadas da pasta (valem sobre tudo)

- Respostas em português do Brasil. Nomes de arquivo sem espaços nem acentos.
- Nada instalado globalmente sem perguntar. Godot é portátil: fica em `C:\Stack\apps\Godot`.
- Nada de IA local (máquina fraca). Imagem/som por IA: Hugging Face ou IAs do navegador.
- A stack web da Squad (Firebase, Sheets, Mercado Pago, Netlify) **não se aplica** a este jogo de PC.

## Comandos (Git Bash, na pasta do projeto)

- Godot: `C:\Stack\apps\Godot\Godot_v4.7.2-stable_win64_console.exe` (editor: o `.exe` sem `_console`).
- Gerar mundo: `--headless --path . --script res://tools/bake_world.gd -- --area=proto` (ou `--area=full`).
- Testes: `--path . -- --bench=rota` (janela, GPU), `--headless --path . -- --bench=persist` e depois `persist_check`, `--bench=foto` (captura em `benchmarks/`), `--headless --path . -- --bench=movimento` (pista de teste do controle).
- Publicar web: `bash tools/publicar_web.sh "mensagem"` (ramo gh-pages → https://firstking1995.github.io/wildhaven/).
- Repositório: github.com/FirstKing1995/wildhaven (público por enquanto, a pedido do usuário; fechar antes da plataforma final).

## Mapa do projeto

- `docs/` — GDD, arquitetura, roadmap, pesquisa, licenças, desempenho, changelog
- `.claude/skills/` — Skills do projeto (Godot, mundo aberto, Terrain3D, save, desempenho)
- `project.godot` e pastas `scenes/ scripts/ data/ world/ assets/ ui/ tests/` na raiz — criados na Fase 0, seguindo a estrutura do documento-mestre

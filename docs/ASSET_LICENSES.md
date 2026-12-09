# WILDHAVEN — Licenças de assets e dependências

Regra: nada entra no projeto sem uma linha aqui. Sem licença identificável = não usa. "Grátis" não quer dizer "pode vender".

Prioridade: CC0 (Poly Haven, Kenney, Quaternius, ambientCG) > CC-BY (exige crédito) > licenças próprias de cada site (ler caso a caso: Fab, Mixamo, Freesound).

## Dependências de software

| Nome | Autor | Origem | Licença | Versão | Data | Restrições | Atribuição |
|---|---|---|---|---|---|---|---|
| Godot Engine | Godot contributors | github.com/godotengine/godot/releases (SHA-512 conferido) | MIT | 4.7.2-stable | 06/12/2026 | Nenhuma | Aviso de licença no jogo/créditos |
| Terrain3D | Cory Petkovsek, Roope Palmroos e contribuidores | github.com/TokisanGames/Terrain3D/releases | MIT | 1.1.0-stable | 06/12/2026 | Nenhuma | Texto MIT em `addons/terrain_3d/LICENSE.txt` |
| Texturas do terreno (provisórias) | geradas por código (ruído), baseado no exemplo do Terrain3D | — | MIT (exemplo) / próprio | — | 06/12/2026 | Nenhuma | — |

## Assets (modelos, texturas, sons, músicas, fontes)

| Nome | Autor | Site | Licença | Link original | Data | Restrições | Atribuição |
|---|---|---|---|---|---|---|---|
| Stylized Nature MegaKit (versão Standard grátis: 68 modelos glTF + texturas) | Quaternius | quaternius.itch.io | CC0 1.0 (domínio público; texto em `assets/terceiros/quaternius_nature/LICENSE_CC0.txt`) | https://quaternius.itch.io/stylized-nature-megakit | 08/12/2026 | Nenhuma. 09/12: flores, trevo, pedrinhas e cogumelo do mesmo pacote viram enfeites da grama (`tools/importar_detalhes.gd`, malhas simplificadas) | Opcional (créditos: "Modelos de natureza por Quaternius") |

## Alertas
- **Mixamo:** termos da Adobe permitem uso em jogos, mas exigem conta Adobe e proíbem redistribuir os arquivos soltos. Confirmar os termos no dia do uso.
- **Freesound:** cada som tem licença própria (CC0, CC-BY, CC-BY-NC). **NC = não comercial = proibido aqui.**
- **Fab:** conferir a licença de cada item; nem todo item grátis permite uso fora da Unreal.
- **Arte por IA:** registrar a ferramenta, a conta e os termos de uso comercial do serviço na data da geração.

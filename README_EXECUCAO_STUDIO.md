# GNOSE PRIMORDIAL — MUNDO 1: PLANO ESPIRITUAL DE TRANSIÇÃO

Estrutura independente de construção do **Mundo 1 completo (`20.000 × 20.000` studs em 4 tiles contínuos)** para Roblox Studio, sem interferir em nenhuma outra experiência da sua conta.

---

## Como Executar na Nova Experience Aberta no Roblox Studio

### Opção 1 — Plugin Local em 1 Clique (Recomendada para a nova Experience já aberta)
1. Copie o arquivo:
   `mundo1_plano_transicao/dist/GnosePrimordial_Mundo1_Plugin.rbxmx`
   para a pasta de Plugins locais do seu Roblox Studio:
   - **Windows**: `%LOCALAPPDATA%\Roblox\Plugins\`
   - **macOS**: `~/Documents/Roblox/Plugins/`
2. Reinicie/recarregue a **nova Experience vazia** no Roblox Studio.
3. Na aba **Plugins**, aparecerá a barra **`Gnose Primordial — Mundo 1`** com os botões:
   - **`0. Diag / 16-bit`**: verifica Expanded/Massive Terrain e executa o teste real de precisão 16-bit (opcionalmente após importar `heightmaps_16bit/calibration_ramp_16bit.png` em `Size=(1024,1024,1024), Position=(0,512,0)`).
   - **`CONSTRUIR TUDO`**: executa a construção integral do Mundo 1 em sequência segura (`Terreno 20k×20k em 4 tiles` → `Auditoria de Costuras` → `4 Cidades + Casa Inicial + 3 Vilarejos` → `Vegetação Multi-Espécies + 52 Estruturas Independentes` → `Iluminação/Atmosfera/Água Ciano` → `Auditoria Final`).
   - Ou execute cada botão numerado (`1.` a `6.`) separadamente para inspecionar cada etapa no viewport.

### Opção 2 — Abrir o Place XML Independente (`.rbxlx`) + Command Bar
1. Abra `mundo1_plano_transicao/dist/GnosePrimordial_Mundo1_Place.rbxlx` diretamente no Roblox Studio (já vem com `StreamingEnabled`, `Lighting`, `Atmosphere`, `Terrain.WaterColor` ciano e pastas do `Workspace` configuradas).
2. Abra **View → Command Bar** e execute:
   ```lua
   require(game.ServerStorage.GnosePrimordial_Builder.Mundo1_Runner).BuildAll()
   ```
3. Para publicar na sua nova Experience: **File → Publish to Roblox As… → Create New Experience (`Gnose Primordial`)**.

### Opção 3 — Projeto Rojo (`default.project.json`)
Sincronize `default.project.json` com o Studio e execute `require(game.ServerStorage.GnosePrimordial_Builder.Plugin.GnosePrimordial_Mundo1_Plugin).BuildAll()` na Command Bar.

---

## Arquivos-Fonte 16-bit (Terrain Importer)
Os 4 tiles PNG 16-bit (`2501 × 2501 px`, erro de borda `uint16 == 0`) e 4 colormaps RGB oficiais estão em:
- `mundo1_plano_transicao/heightmaps_16bit/tile_{NW,NE,SW,SE}_height_16bit.png`
- `mundo1_plano_transicao/heightmaps_16bit/tile_{NW,NE,SW,SE}_colormap.png`
- `mundo1_plano_transicao/heightmaps_16bit/calibration_ramp_16bit.png`
- `mundo1_plano_transicao/heightmaps_16bit/terrain_metadata.json`

## Auditorias Incluídas no Studio
- **Costura dos 4 Tiles (`SeamAuditor`)**: 5.000 pares de raycast ao longo de `X = 0` e `Z = 0` + interseção quádrupla `(0, 0)` + continuidade de água nos rios.
- **Encaixe Topográfico (`TopoValidator` + `WorldAuditor`)**: malha proporcional ao footprint (`4–16 st`) + anel de margem contra precipícios + verificação de todos os plintos contra flutuação/soterramento.
- **Segurança (`SecurityScanner`, Seção 26)**: varredura completa da árvore `Workspace.GnosePrimordial_Mundo1` garantindo `0` scripts embutidos nos assets ambientais.

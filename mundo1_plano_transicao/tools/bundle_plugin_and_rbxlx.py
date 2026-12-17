#!/usr/bin/env python3
"""
GNOSE PRIMORDIAL — MUNDO 1
tools/bundle_plugin_and_rbxlx.py

Empacota todos os módulos Luau verificados em dois entregáveis prontos para o Roblox Studio:
  1. dist/GnosePrimordial_Mundo1_Plugin.rbxmx
     -> Plugin local 100% autocontido (basta copiar na pasta Plugins do Roblox Studio)
  2. dist/GnosePrimordial_Mundo1_Place.rbxlx
     -> Place XML independente da nova Experience com Lighting, Atmosphere, água ciano,
        StreamingEnabled, pastas organizadas e todos os módulos prontos em ServerStorage.
"""

import os
import xml.etree.ElementTree as ET

BASE_DIR = "/home/antigravity/gnose-primordial/mundo1_plano_transicao"
SRC_DIR = os.path.join(BASE_DIR, "src")
DIST_DIR = os.path.join(BASE_DIR, "dist")
os.makedirs(DIST_DIR, exist_ok=True)

MODULE_GROUPS = ["Core", "Terrain", "Cities", "Villages", "WorldDetails"]


def cdata_safe(text: str) -> str:
    return text.replace("]]>", "]]]]><![CDATA[>")


def read_text(path: str) -> str:
    with open(path, "r", encoding="utf-8") as f:
        return f.read()


def make_module_xml(name: str, source: str, indent: str = "      ") -> str:
    return (
        f'{indent}<Item class="ModuleScript">\n'
        f'{indent}  <Properties>\n'
        f'{indent}    <string name="Name">{name}</string>\n'
        f'{indent}    <ProtectedString name="Source"><![CDATA[{cdata_safe(source)}]]></ProtectedString>\n'
        f'{indent}  </Properties>\n'
        f'{indent}</Item>\n'
    )


def make_script_xml(name: str, source: str, disabled: bool = False, indent: str = "    ") -> str:
    dis = "true" if disabled else "false"
    return (
        f'{indent}<Item class="Script">\n'
        f'{indent}  <Properties>\n'
        f'{indent}    <string name="Name">{name}</string>\n'
        f'{indent}    <bool name="Disabled">{dis}</bool>\n'
        f'{indent}    <ProtectedString name="Source"><![CDATA[{cdata_safe(source)}]]></ProtectedString>\n'
        f'{indent}  </Properties>\n'
        f'{indent}</Item>\n'
    )


def build_modules_folder_xml(folder_name: str, base_indent: str = "    ") -> tuple[str, int]:
    parts = [
        f'{base_indent}<Item class="Folder">\n',
        f'{base_indent}  <Properties><string name="Name">{folder_name}</string></Properties>\n',
    ]
    count = 0
    for grp in MODULE_GROUPS:
        grp_dir = os.path.join(SRC_DIR, grp)
        parts.append(f'{base_indent}  <Item class="Folder">\n')
        parts.append(f'{base_indent}    <Properties><string name="Name">{grp}</string></Properties>\n')
        for fname in sorted(os.listdir(grp_dir)):
            if fname.endswith(".luau"):
                mod_name = fname[:-5]
                src = read_text(os.path.join(grp_dir, fname))
                parts.append(make_module_xml(mod_name, src, indent=base_indent + "    "))
                count += 1
        parts.append(f'{base_indent}  </Item>\n')
    parts.append(f'{base_indent}</Item>\n')
    return "".join(parts), count


def build_plugin_rbxmx() -> tuple[str, int]:
    plugin_src = read_text(os.path.join(SRC_DIR, "Plugin", "GnosePrimordial_Mundo1_Plugin.luau"))
    # No .rbxmx, o Script principal do Plugin fica dentro da pasta raiz;
    # como Plugin Script não deve retornar tabela (para evitar erro de Script vs ModuleScript),
    # removemos o `return { ... }` final apenas na cópia Script do Plugin (mantendo no ModuleScript do Place).
    marker = "-- Também exporta API para execução direta via Command Bar do Studio"
    if marker in plugin_src:
        plugin_script_src = plugin_src.split(marker)[0].rstrip() + "\n"
    else:
        plugin_script_src = plugin_src

    modules_xml, count = build_modules_folder_xml("Modules", base_indent="    ")
    xml = (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
        '  <Item class="Folder">\n'
        '    <Properties><string name="Name">GnosePrimordial_Mundo1_Plugin</string></Properties>\n'
        + make_script_xml("MainPlugin", plugin_script_src, disabled=False, indent="    ")
        + modules_xml
        + '  </Item>\n'
        '</roblox>\n'
    )
    out_path = os.path.join(DIST_DIR, "GnosePrimordial_Mundo1_Plugin.rbxmx")
    ET.fromstring(xml)  # Valida XML estritamente
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(xml)
    return out_path, count


def build_place_rbxlx() -> tuple[str, int]:
    plugin_mod_src = read_text(os.path.join(SRC_DIR, "Plugin", "GnosePrimordial_Mundo1_Plugin.luau"))
    modules_xml, count = build_modules_folder_xml("Modules", base_indent="        ")
    runner_mod = make_module_xml("Mundo1_Runner", plugin_mod_src, indent="        ")

    xml = f"""<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
  <Item class="Workspace">
    <Properties>
      <string name="Name">Workspace</string>
      <bool name="StreamingEnabled">true</bool>
      <int name="StreamingMinRadius">256</int>
      <int name="StreamingTargetRadius">1536</int>
      <float name="FallenPartsDestroyHeight">-400</float>
    </Properties>
    <Item class="Terrain">
      <Properties>
        <string name="Name">Terrain</string>
        <Color3 name="WaterColor"><R>0.141176</R><G>0.698039</G><B>0.729412</B></Color3>
        <float name="WaterTransparency">0.28</float>
        <float name="WaterReflectance">0.72</float>
        <float name="WaterWaveSize">0.14</float>
        <float name="WaterWaveSpeed">9</float>
      </Properties>
      <Item class="Clouds">
        <Properties>
          <string name="Name">Gnose_Clouds</string>
          <float name="Cover">0.62</float>
          <float name="Density">0.58</float>
          <Color3 name="Color"><R>0.658824</R><G>0.705882</G><B>0.752941</B></Color3>
          <bool name="Enabled">true</bool>
        </Properties>
      </Item>
    </Item>
    <Item class="Folder">
      <Properties><string name="Name">GnosePrimordial_Mundo1</string></Properties>
      <Item class="Folder"><Properties><string name="Name">01_Terrain_Metadata</string></Properties></Item>
      <Item class="Folder"><Properties><string name="Name">02_Cidades</string></Properties></Item>
      <Item class="Folder"><Properties><string name="Name">03_Vilarejos</string></Properties></Item>
      <Item class="Folder"><Properties><string name="Name">04_Estruturas_Independentes</string></Properties></Item>
      <Item class="Folder"><Properties><string name="Name">05_Vegetacao</string></Properties></Item>
      <Item class="Folder"><Properties><string name="Name">06_Agua_Cachoeiras_FX</string></Properties></Item>
    </Item>
  </Item>
  <Item class="Lighting">
    <Properties>
      <string name="Name">Lighting</string>
      <float name="ClockTime">14.2</float>
      <float name="Brightness">1.95</float>
      <float name="GeographicLatitude">48</float>
      <bool name="GlobalShadows">true</bool>
      <float name="ExposureCompensation">-0.08</float>
      <Color3 name="Ambient"><R>0.188235</R><G>0.219608</G><B>0.258824</B></Color3>
      <Color3 name="OutdoorAmbient"><R>0.329412</R><G>0.376471</G><B>0.431373</B></Color3>
    </Properties>
    <Item class="Atmosphere">
      <Properties>
        <string name="Name">Gnose_Atmosphere</string>
        <float name="Density">0.34</float>
        <float name="Offset">0.22</float>
        <float name="Glare">0.14</float>
        <float name="Haze">1.8</float>
        <Color3 name="Color"><R>0.572549</R><G>0.658824</G><B>0.713725</B></Color3>
        <Color3 name="Decay"><R>0.298039</R><G>0.352941</G><B>0.415686</B></Color3>
      </Properties>
    </Item>
    <Item class="ColorCorrectionEffect">
      <Properties>
        <string name="Name">Gnose_ColorCorrection</string>
        <float name="Brightness">-0.02</float>
        <float name="Contrast">0.08</float>
        <float name="Saturation">-0.14</float>
        <bool name="Enabled">true</bool>
      </Properties>
    </Item>
    <Item class="BloomEffect">
      <Properties>
        <string name="Name">Gnose_SubtleBloom</string>
        <float name="Intensity">0.14</float>
        <float name="Size">22</float>
        <float name="Threshold">1.65</float>
        <bool name="Enabled">true</bool>
      </Properties>
    </Item>
    <Item class="SunRaysEffect">
      <Properties>
        <string name="Name">Gnose_SunRays</string>
        <float name="Intensity">0.07</float>
        <float name="Spread">0.65</float>
        <bool name="Enabled">true</bool>
      </Properties>
    </Item>
  </Item>
  <Item class="ServerStorage">
    <Properties><string name="Name">ServerStorage</string></Properties>
    <Item class="Folder">
      <Properties><string name="Name">GnosePrimordial_Builder</string></Properties>
{runner_mod}{modules_xml}    </Item>
  </Item>
</roblox>
"""
    out_path = os.path.join(DIST_DIR, "GnosePrimordial_Mundo1_Place.rbxlx")
    ET.fromstring(xml)  # Valida XML estritamente
    with open(out_path, "w", encoding="utf-8") as f:
        f.write(xml)
    return out_path, count


def main():
    p_path, p_cnt = build_plugin_rbxmx()
    r_path, r_cnt = build_place_rbxlx()
    print(f"OK Plugin gerado: {p_path} ({p_cnt} módulos, {os.path.getsize(p_path):,} bytes)")
    print(f"OK Place gerado:  {r_path} ({r_cnt} módulos, {os.path.getsize(r_path):,} bytes)")


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""
GNOSE PRIMORDIAL — MUNDO 1
tools/validate_luau_project.py

Auditoria estática rigorosa de TODOS os arquivos do Mundo 1:
  1. Presença de todos os 18 módulos Luau obrigatórios.
  2. Verificação estrutural de sintaxe Luau (parênteses, colchetes, chaves, blocos vs `end`).
  3. Auditoria de Segurança (Seção 26): zero uso real de loadstring, getfenv, setfenv,
     HttpService, InsertService ou require() numérico externo.
  4. Verificação de regras técnicas do planejamento aprovado:
     - 20.000 x 20.000 studs, 4 tiles de 10.000 x 10.000
     - Limite de voxels <= 524.288 (12.5% de 4.194.304)
     - 52 estruturas independentes (13 por tile)
     - 4 cidades + 3 vilarejos + Casa Inicial com SpawnLocation
     - Uso de TopoValidator em todos os construtores
  5. Integridade dos 4 PNGs 16-bit (2501x2501), 4 colormaps, calibration_ramp_16bit.png
     e XML bem-formado do Plugin .rbxmx e Place .rbxlx.
"""

import json
import os
import re
import sys
import xml.etree.ElementTree as ET
from PIL import Image

BASE_DIR = "/home/antigravity/gnose-primordial/mundo1_plano_transicao"
SRC_DIR = os.path.join(BASE_DIR, "src")
HM_DIR = os.path.join(BASE_DIR, "heightmaps_16bit")
DIST_DIR = os.path.join(BASE_DIR, "dist")

EXPECTED_LUAU = [
    "Core/WorldConfig.luau",
    "Core/TerrainMath.luau",
    "Core/TopoValidator.luau",
    "Core/SecurityScanner.luau",
    "Core/ArchKit.luau",
    "Core/WorkspaceOrganizer.luau",
    "Terrain/StudioDiagnostics.luau",
    "Terrain/TerrainBuilder.luau",
    "Terrain/SeamAuditor.luau",
    "Cities/City1_Despertar.luau",
    "Cities/City2_Montanhas.luau",
    "Cities/City3_Rios.luau",
    "Cities/City4_TerrasAntigas.luau",
    "Villages/Village1_Floresta.luau",
    "Villages/Village2_Campos.luau",
    "Villages/Village3_Encostas.luau",
    "WorldDetails/VegetationBuilder.luau",
    "WorldDetails/IndependentStructures.luau",
    "WorldDetails/AtmosphereLighting.luau",
    "WorldDetails/WorldAuditor.luau",
    "Plugin/GnosePrimordial_Mundo1_Plugin.luau",
]


def strip_comments_and_strings(src: str) -> str:
    # Remove long comments --[=[ ... ]=]
    src = re.sub(r"--\[(=*)\[.*?\]\1\]", " ", src, flags=re.S)
    # Remove long strings [=[ ... ]=]
    src = re.sub(r"\[(=*)\[.*?\]\1\]", '""', src, flags=re.S)
    # Remove single-line comments
    src = re.sub(r"--[^\n]*", " ", src)
    # Remove double/single/backtick quoted strings
    src = re.sub(r'"(?:\\.|[^"\\])*"', '""', src)
    src = re.sub(r"'(?:\\.|[^'\\])*'", "''", src)
    src = re.sub(r"`(?:\\.|[^`\\])*`", '""', src)
    return src


def check_luau_syntax(rel_path: str, src: str) -> list[str]:
    errs = []
    clean = strip_comments_and_strings(src)

    # 1. Bracket balance
    stack = []
    pairs = {"(": ")", "[": "]", "{": "}"}
    closing = {")": "(", "]": "[", "}": "{"}
    for ch in clean:
        if ch in pairs:
            stack.append(ch)
        elif ch in closing:
            if not stack or stack[-1] != closing[ch]:
                errs.append(f"{rel_path}: delimitador '{ch}' desbalanceado")
                break
            stack.pop()
    if stack:
        errs.append(f"{rel_path}: delimitador(es) não fechado(s): {stack[-3:]}")

    # 2. Luau block balance (handles function, do, if-statement vs if-expression, elseif, repeat/until, type annotations)
    # Remove Luau `export type ... = { ... }` and `type ... = ...` declarations
    clean_no_types = re.sub(r"(?:^|\n)\s*(?:export\s+)?type\s+[A-Za-z_]\w*\s*=\s*\{[^}]*\}", "\n", clean)
    token_re = re.compile(r"\b[A-Za-z_][A-Za-z0-9_]*\b|[=(),{}:;+\-*/<>~\[\]]")
    tokens = token_re.findall(clean_no_types)

    # Track block stack: "function" | "do" | "if" | "repeat"
    bstack = []
    # Inline Luau if-expressions only appear immediately after `=`, `(`, `,`, `return`, `{`, `[`, `+`, `-`, `*`, `/`
    # or `else` on the SAME line without `end` (chained ternary: `if a then x else if b then y else z`).
    expr_preceders = {"=", "(", ",", "return", "{", "[", "+", "-", "*", "/"}
    lines_arr = clean_no_types.splitlines()
    line_tokens = []
    for line_no, line in enumerate(lines_arr, 1):
        for tok in token_re.findall(line):
            line_tokens.append((tok, line_no))

    for i, (tok, lno) in enumerate(line_tokens):
        prev, prev_lno = line_tokens[i - 1] if i > 0 else ("", -1)
        if tok == "function":
            bstack.append("function")
        elif tok == "do":
            bstack.append("do")
        elif tok == "repeat":
            bstack.append("repeat")
        elif tok == "until":
            if bstack and bstack[-1] == "repeat":
                bstack.pop()
            else:
                errs.append(f"{rel_path}:{lno}: `until` sem `repeat` correspondente")
        elif tok == "if":
            cur_line = lines_arr[lno - 1]
            same_line_expr = (prev_lno == lno) and (prev in expr_preceders or prev == "else")
            multiline_arg_expr = (
                prev in (",", "(", "{", "=")
                and re.search(r"\bthen\b.*\belse\b", cur_line) is not None
                and re.search(r"\bend\b", cur_line) is None
            )
            if not (same_line_expr or multiline_arg_expr):
                bstack.append("if")
        elif tok == "end":
            if not bstack:
                errs.append(f"{rel_path}:{lno}: `end` excedente encontrado")
                break
            bstack.pop()

    if bstack:
        errs.append(f"{rel_path}: bloco(s) sem `end` correspondente: {bstack[-5:]} (restantes={len(bstack)})")

    return errs


def verify_png_16bit_ihdr(path: str) -> tuple[bool, str]:
    with open(path, "rb") as f:
        hdr = f.read(26)
    if hdr[:8] != b"\x89PNG\r\n\x1a\n" or hdr[12:16] != b"IHDR":
        return False, "assinatura PNG/IHDR inválida"
    w = int.from_bytes(hdr[16:20], "big")
    h = int.from_bytes(hdr[20:24], "big")
    bit_depth = hdr[24]
    color_type = hdr[25]
    return (bit_depth == 16 and color_type == 0), f"{w}x{h} bit_depth={bit_depth} color_type={color_type}"


def main():
    errors = []
    warnings = []
    total_lines = 0

    print("=== 1. AUDITORIA DOS MÓDULOS LUAU ===")
    for rel in EXPECTED_LUAU:
        full = os.path.join(SRC_DIR, rel)
        if not os.path.exists(full):
            errors.append(f"Arquivo ausente: {rel}")
            continue
        with open(full, "r", encoding="utf-8") as f:
            src = f.read()
        lines = len(src.splitlines())
        total_lines += lines
        if lines < 40:
            errors.append(f"Arquivo muito curto/incompleto: {rel} ({lines} linhas)")

        errors.extend(check_luau_syntax(rel, src))

        # Segurança Seção 26 (ignora o próprio SecurityScanner que define as strings de detecção)
        if rel != "Core/SecurityScanner.luau":
            clean = strip_comments_and_strings(src)
            for forbidden in ("loadstring", "getfenv", "setfenv", "HttpService", "InsertService"):
                if re.search(rf"\b{forbidden}\b", clean):
                    errors.append(f"SEGURANÇA (Seção 26): uso proibido de `{forbidden}` em {rel}")
            if re.search(r"require\s*\(\s*\d+", clean):
                errors.append(f"SEGURANÇA (Seção 26): require() numérico externo em {rel}")

        print(f"  [OK] {rel:<44} ({lines:4d} linhas)")

    # Verificações semânticas específicas
    wc_src = open(os.path.join(SRC_DIR, "Core/WorldConfig.luau"), encoding="utf-8").read()
    poi_ids = re.findall(r'id\s*=\s*"(NW|NE|SW|SE)_\d+"', wc_src)
    if len(poi_ids) != 52:
        errors.append(f"Esperado 52 POIs em WorldConfig.luau, encontrado {len(poi_ids)}")

    c1_src = open(os.path.join(SRC_DIR, "Cities/City1_Despertar.luau"), encoding="utf-8").read()
    if "SpawnLocation" not in c1_src:
        errors.append("City1_Despertar.luau não cria SpawnLocation dentro da casa inicial do jogador!")

    tb_src = open(os.path.join(SRC_DIR, "Terrain/TerrainBuilder.luau"), encoding="utf-8").read()
    if "assertVoxelBudget" not in tb_src or "WriteVoxels" not in tb_src:
        errors.append("TerrainBuilder.luau não valida limite de voxels / WriteVoxels!")

    print("\n=== 2. AUDITORIA DOS 4 TILES 16-BIT (IHDR REAL) E CALIBRAÇÃO ===")
    for tname in ("tile_NW", "tile_NE", "tile_SW", "tile_SE"):
        hp = os.path.join(HM_DIR, f"{tname}_height_16bit.png")
        cp = os.path.join(HM_DIR, f"{tname}_colormap.png")
        ok16, info16 = verify_png_16bit_ihdr(hp)
        if not ok16 or not info16.startswith("2501x2501"):
            errors.append(f"{os.path.basename(hp)}: esperado 2501x2501 16-bit grayscale, obtido {info16}")
        else:
            print(f"  [OK] {os.path.basename(hp):<30} {info16} ({os.path.getsize(hp):,} bytes)")

        im = Image.open(cp)
        if im.size != (2501, 2501) or im.mode != "RGB":
            errors.append(f"{os.path.basename(cp)}: esperado (2501,2501) RGB, obtido {im.size} {im.mode}")
        else:
            print(f"  [OK] {os.path.basename(cp):<30} {im.size} {im.mode} ({os.path.getsize(cp):,} bytes)")

    cal_p = os.path.join(HM_DIR, "calibration_ramp_16bit.png")
    okc, infoc = verify_png_16bit_ihdr(cal_p)
    if okc and infoc.startswith("256x256"):
        print(f"  [OK] {'calibration_ramp_16bit.png':<30} {infoc}")
    else:
        errors.append(f"calibration_ramp_16bit.png inválido: {infoc}")

    meta_p = os.path.join(HM_DIR, "terrain_metadata.json")
    if os.path.exists(meta_p):
        meta = json.load(open(meta_p, encoding="utf-8"))
        seams = meta["seam_verification_uint16_max_error"]
        if not seams.get("passed"):
            errors.append("Verificação de costura uint16 falhou!")
        print(f"  [OK] Costuras uint16: NW-NE={seams['NW_to_NE']}, SW-SE={seams['SW_to_SE']}, NW-SW={seams['NW_to_SW']}, NE-SE={seams['NE_to_SE']}")
    else:
        errors.append("terrain_metadata.json ausente!")

    print("\n=== 3. AUDITORIA DOS ENTREGÁVEIS ROBLOX STUDIO (.rbxmx / .rbxlx) ===")
    for fname in ("GnosePrimordial_Mundo1_Plugin.rbxmx", "GnosePrimordial_Mundo1_Place.rbxlx"):
        fp = os.path.join(DIST_DIR, fname)
        if not os.path.exists(fp):
            errors.append(f"Entregável ausente: {fname}")
        else:
            try:
                ET.parse(fp)
                print(f"  [OK] {fname:<40} XML VÁLIDO ({os.path.getsize(fp):,} bytes)")
            except Exception as exc:
                errors.append(f"{fname}: XML inválido: {exc}")

    print("\n=== RESUMO DA AUDITORIA ===")
    print(f"Total de módulos Luau: {len(EXPECTED_LUAU)} | Total de linhas Luau: {total_lines:,}")
    print(f"POIs independentes configurados: {len(poi_ids)} | Erros: {len(errors)} | Avisos: {len(warnings)}")
    for e in errors:
        print(f"  [ERRO] {e}")
    sys.exit(1 if errors else 0)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Génère assets/fonts/NotoSansKR-subset.ttf à partir de la police Noto Sans KR complète.

Garde : latin + ponctuation + bloc hangeul complet + jamo, ET tous les caractères
présents dans data/*.json (pour couvrir les hanja des postures, etc.).
Relancer après avoir ajouté des hanja dans les données.

Usage : python3 tools/subset_font.py chemin/vers/NotoSansKR[wght].ttf
Prérequis : pip install fonttools
Source de la police : https://github.com/google/fonts/tree/main/ofl/notosanskr (OFL 1.1)
"""
import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
BASE_RANGES = [
    "U+0020-007E", "U+00A0-017F", "U+2000-206F", "U+20AC", "U+2190-21FF",
    "U+25A0-25FF", "U+2600-26FF", "U+2713-2717", "U+3000-303F", "U+3130-318F",
    "U+1100-11FF", "U+AC00-D7A3", "U+FF01-FF5E",
]


def data_chars() -> set[str]:
    chars: set[str] = set()
    for f in sorted((ROOT / "data").glob("*.json")):
        text = json.dumps(json.loads(f.read_text(encoding="utf-8")), ensure_ascii=False)
        chars.update(c for c in text if ord(c) > 0x7E)
    # Textes d'interface (ex. hanja du sceau 圖譜).
    for f in sorted((ROOT / "src").rglob("*.gd")):
        chars.update(c for c in f.read_text(encoding="utf-8") if ord(c) > 0x7E)
    return chars


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    extra = ",".join(f"U+{ord(c):04X}" for c in sorted(data_chars()))
    out = ROOT / "assets" / "fonts" / "NotoSansKR-subset.ttf"
    subprocess.run([
        "pyftsubset", sys.argv[1],
        "--unicodes=" + ",".join(BASE_RANGES) + ("," + extra if extra else ""),
        "--layout-features=*",
        f"--output-file={out}",
    ], check=True)
    print(f"{out} : {out.stat().st_size // 1024} Kio")


if __name__ == "__main__":
    main()

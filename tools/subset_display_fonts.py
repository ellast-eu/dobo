#!/usr/bin/env python3
"""Sous-ensembles des polices de titre (thème de l'application).

- Gowun Batang (Regular, Bold) : titres français à empattements.
- Nanum Brush Script : mots coréens au pinceau (titres, marque).
Gardent : latin + ponctuation + tous les caractères non ASCII présents dans
data/*.json et src/**/*.gd (textes d'interface). Relancer après avoir ajouté
des titres ou du contenu.

Usage : python3 tools/subset_display_fonts.py DOSSIER_DES_POLICES
  (fichiers attendus : GowunBatang-Regular.ttf, GowunBatang-Bold.ttf,
   NanumBrushScript-Regular.ttf — https://github.com/google/fonts, OFL 1.1)
Prérequis : pip install fonttools
"""
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "fonts"
LATIN = "U+0020-007E,U+00A0-017F,U+2000-206F,U+20AC,U+2190-21FF,U+25A0-25FF"


def used_chars() -> set[str]:
    chars: set[str] = set()
    for f in list((ROOT / "data").glob("*.json")) + list((ROOT / "src").rglob("*.gd")):
        chars.update(c for c in f.read_text(encoding="utf-8") if ord(c) > 0x7E)
    return chars


def subset(src: pathlib.Path, dst: str, extra: set[str]) -> None:
    uni = LATIN + "," + ",".join(f"U+{ord(c):04X}" for c in sorted(extra))
    out = OUT / dst
    subprocess.run(["pyftsubset", str(src), f"--unicodes={uni}", "--layout-features=*",
                    f"--output-file={out}"], check=True)
    print(f"{out.name} : {out.stat().st_size // 1024} Kio")


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    src = pathlib.Path(sys.argv[1])
    chars = used_chars()
    subset(src / "GowunBatang-Regular.ttf", "GowunBatang-Regular-subset.ttf", chars)
    subset(src / "GowunBatang-Bold.ttf", "GowunBatang-Bold-subset.ttf", chars)
    subset(src / "NanumBrushScript-Regular.ttf", "NanumBrush-subset.ttf", chars)


if __name__ == "__main__":
    main()

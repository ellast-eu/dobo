#!/usr/bin/env python3
"""Découpe les gravures du 雙手刀 (Muyedobotongji, 1790, vol. 2) dans le scan PDF.

Entrée : le PDF du volume 2 (scans de l'université de Tsukuba). Les pages et les
cadres sont ceux de ce scan précis (pages 5 à 10, rendues à 200 dpi).
Sortie : assets/manuels/ssangsudo_NN.png (encre seule, fond transparent) et
assets/manuels/ssangsudo_zongdo.png (schéma d'ensemble 雙手刀總圖).

Usage : python3 tools/extract_gravures.py volume2.pdf
Nécessite pdftoppm (poppler), Pillow, numpy, scipy.
"""
import pathlib
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets/manuels"
DPI = 200
K = DPI / 110  # cadres relevés sur un rendu à 110 dpi
PANELS = {"L": (310, 735), "R": (822, 1245)}  # panneaux d'illustration, page gauche / droite
# Ordre de lecture : page de droite puis de gauche ; sur une page, figure de droite d'abord.
PAGES = [(5, ["L"]), (6, ["R", "L"]), (7, ["R", "L"]), (8, ["R", "L"]), (9, ["R"])]
INK = (42, 33, 24)  # encre brun-noir


def ink_only(img: Image.Image, height: int) -> Image.Image:
    """Fond papier → transparent, taches isolées supprimées, encre conservée."""
    a = np.array(img.convert("L")).astype(np.float32)
    mask = a < 150
    lab, n = ndimage.label(mask)
    sizes = ndimage.sum(mask, lab, range(1, n + 1))
    keep = np.isin(lab, np.nonzero(sizes >= 40)[0] + 1)
    alpha = np.clip((185 - a) / 120, 0, 1) * keep
    out = np.zeros(a.shape + (4,), np.uint8)
    out[..., :3] = INK
    out[..., 3] = (alpha * 255).astype(np.uint8)
    im = Image.fromarray(out, "RGBA")
    w = round(im.width * height / im.height)
    return im.resize((w, height), Image.LANCZOS)


def main() -> None:
    pdf = sys.argv[1]
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        subprocess.run(["pdftoppm", "-r", str(DPI), "-gray", "-png", "-f", "5", "-l", "10", pdf, f"{tmp}/p"], check=True)
        pages = {int(p.stem.split("-")[-1]): Image.open(p).convert("L") for p in pathlib.Path(tmp).glob("p-*.png")}
        n = 0
        for pg, sides in PAGES:
            im = pages[pg]
            a = np.array(im)
            for side in sides:
                x0, x1 = [int(v * K) for v in PANELS[side]]
                y0, y1 = int(630 * K) + 10, int(925 * K) - 10
                x0, x1 = x0 + 20, x1 - 20
                sub = ndimage.binary_opening(a[y0:y1, x0:x1] < 130, iterations=1)
                lab, _ = ndimage.label(ndimage.binary_dilation(sub, iterations=10))
                objs = [sl for sl in ndimage.find_objects(lab) if sl[0].stop - sl[0].start > 150]
                for sl in sorted(objs, key=lambda s: -s[1].start):
                    n += 1
                    box = (x0 + sl[1].start - 15, y0 + sl[0].start - 15, x0 + sl[1].stop + 15, y0 + sl[0].stop + 15)
                    ink_only(im.crop(box), 360).save(OUT / f"ssangsudo_{n:02d}.png", optimize=True)
        assert n == 15, f"{n} gravures trouvées au lieu de 15"
        spread = pages[10].crop((int(280 * K), int(280 * K), int(1255 * K), int(945 * K)))
        ink_only(spread, 900).save(OUT / "ssangsudo_zongdo.png", optimize=True)
    print("15 gravures + schéma d'ensemble écrits dans", OUT)


main()

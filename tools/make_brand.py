#!/usr/bin/env python3
"""Génère l'icône (Android adaptative + 192 px) et l'écran de démarrage.

Éléments : fond encre, 검 (« sabre ») au pinceau, trait de coupe, sceau rouge
圖譜 (dobo, « recueil illustré »). Polices du dépôt (Nanum Brush Script, Noto Sans KR, OFL).
Usage : python3 tools/make_brand.py      Prérequis : pip install pillow
"""
import pathlib
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
FONTS = ROOT / "assets" / "fonts"
OUT = ROOT / "assets" / "brand"
INK = (15, 13, 11)
IVORY = (239, 230, 210)
RED = (184, 50, 42)
GOLD = (201, 162, 74)


def hanji(size, base=INK, seed=3):
    rnd = random.Random(seed)
    img = Image.new("RGB", size, base)
    px = img.load()
    w, h = size
    for y in range(h):
        for x in range(w):
            d = rnd.randint(-4, 5)
            px[x, y] = tuple(max(0, min(255, c + d)) for c in base)
    dr = ImageDraw.Draw(img)
    for _ in range(int(w * h / 1200)):
        x, y = rnd.random() * w, rnd.random() * h
        pts = []
        for _ in range(rnd.randint(6, 20)):
            x += rnd.uniform(-2, 2)
            y += rnd.uniform(-2, 2)
            pts.append((x, y))
        dr.line(pts, fill=tuple(min(255, c + 14) for c in base), width=1)
    return img


def seal(size, chars="圖譜"):
    s = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(s)
    d.rounded_rectangle((0, 0, size - 1, size - 1), radius=size // 12, fill=RED)
    f = ImageFont.truetype(str(FONTS / "NotoSansKR-subset.ttf"), int(size * 0.42))
    try:
        f.set_variation_by_axes([800])
    except Exception:
        pass
    for i, c in enumerate(chars):
        cx = size * (0.5 if len(chars) == 1 else 0.5)
        cy = size * (0.29 + 0.43 * i) if len(chars) == 2 else size / 2
        d.text((cx, cy), c, font=f, fill=IVORY, anchor="mm")
    return s.filter(ImageFilter.SMOOTH)


def emblem(size, bg=True):
    """Dessin carré : 검 au pinceau, trait de coupe doré, sceau."""
    img = hanji((size, size)).convert("RGBA") if bg else Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Trait de coupe diagonal (lame) en laiton.
    d.line([(size * 0.18, size * 0.80), (size * 0.84, size * 0.16)], fill=GOLD + (255,), width=max(3, size // 60))
    brush = ImageFont.truetype(str(FONTS / "NanumBrush-subset.ttf"), int(size * 0.62))
    d.text((size * 0.46, size * 0.50), "검", font=brush, fill=IVORY + (255,), anchor="mm")
    sl = seal(int(size * 0.22))
    img.alpha_composite(sl, (int(size * 0.66), int(size * 0.64)))
    return img


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    # Icône adaptative Android : avant-plan dans la zone sûre (66 % centraux).
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    fg.alpha_composite(emblem(288, bg=False), (72, 72))
    fg.save(OUT / "icon_foreground_432.png")
    hanji((432, 432)).save(OUT / "icon_background_432.png")
    # Icône classique 192 px (coins arrondis).
    full = emblem(192)
    mask = Image.new("L", (192, 192), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, 191, 191), radius=40, fill=255)
    full.putalpha(mask)
    full.save(OUT / "icon_192.png")
    emblem(512).save(OUT / "icon_512.png")
    # Écran de démarrage (centré sur fond encre).
    sp = hanji((900, 900)).convert("RGBA")
    d = ImageDraw.Draw(sp)
    brush = ImageFont.truetype(str(FONTS / "NanumBrush-subset.ttf"), 210)
    d.text((420, 380), "무예도보", font=brush, fill=IVORY + (255,), anchor="mm")
    sl = seal(104, "圖譜")
    sp.alpha_composite(sl, (700, 300))
    stroke_y = 500
    d.line([(250, stroke_y), (650, stroke_y)], fill=RED + (255,), width=6)
    serif = ImageFont.truetype(str(FONTS / "GowunBatang-Regular-subset.ttf"), 40)
    d.text((450, 580), "Dobo · carnet de révision de sabre coréen", font=serif, fill=GOLD + (255,), anchor="mm")
    sp.convert("RGB").save(OUT / "splash.png")
    print("ok :", ", ".join(p.name for p in sorted(OUT.glob("*.png"))))


if __name__ == "__main__":
    main()

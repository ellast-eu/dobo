#!/usr/bin/env python3
"""Vérifie la cohérence de data/*.json (sans dépendance externe).

- champs obligatoires et types
- ids uniques
- grade_min pointe vers un grade existant
- références de "a_reviser_pour_suivant" résolues (id vocab, id posture, "numbers:A-B")
- "verified" présent partout
- coupes.json : vocabulaire lié existant, au moins un départ et une fin, poses complètes
- manuels.json : gravures présentes, séquence qui ne cite que des postures connues,
  chaque posture présente dans la séquence, liens vers des postures existantes

Usage : python3 tools/validate_data.py   (code retour 1 si erreur)
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
errors: list[str] = []
warnings: list[str] = []


def load(name: str) -> dict:
    return json.loads((DATA / name).read_text(encoding="utf-8"))


def need(entry: dict, keys: list[str], where: str) -> None:
    for k in keys:
        if k not in entry:
            errors.append(f"{where} : champ manquant « {k} »")
    if not isinstance(entry.get("verified"), bool):
        errors.append(f"{where} : « verified » doit être true/false")


def unique(items: list[dict], key: str, where: str) -> set:
    seen: set = set()
    for it in items:
        v = it.get(key)
        if v in seen:
            errors.append(f"{where} : {key} en double « {v} »")
        seen.add(v)
    return seen


grades = load("grades.json")
vocab = load("vocab.json")
postures = load("postures.json")
numbers = load("numbers.json")
coupes = load("coupes.json")
manuels = load("manuels.json")

grade_ids = unique(grades["grades"], "id", "grades.json")
vocab_ids = unique(vocab["vocab"], "id", "vocab.json")
posture_ids = unique(postures["postures"], "id", "postures.json")
number_values = unique(numbers["numbers"], "value", "numbers.json")

if grades.get("current_grade") not in grade_ids:
    errors.append("grades.json : current_grade inconnu")
orders = [g.get("ordre") for g in grades["grades"]]
if sorted(orders) != list(range(1, len(orders) + 1)):
    errors.append("grades.json : « ordre » doit aller de 1 à N sans trou")

for g in grades["grades"]:
    need(g, ["id", "type", "ordre", "fr", "couleur_hex"], f"grade {g.get('id')}")
    if not re.fullmatch(r"#[0-9A-Fa-f]{6}", g.get("couleur_hex", "")):
        errors.append(f"grade {g.get('id')} : couleur_hex invalide")
    for ref in g.get("a_reviser_pour_suivant", []):
        m = re.fullmatch(r"numbers:(\d+)-(\d+)", ref)
        if m:
            for v in range(int(m[1]), int(m[2]) + 1):
                if v not in number_values:
                    errors.append(f"grade {g['id']} : nombre {v} absent de numbers.json")
        elif ref not in vocab_ids and ref not in posture_ids:
            errors.append(f"grade {g['id']} : référence inconnue « {ref} »")

for v in vocab["vocab"]:
    where = f"vocab {v.get('id')}"
    need(v, ["id", "cat", "hangeul", "roman", "fr", "grade_min"], where)
    if v.get("grade_min") not in grade_ids:
        errors.append(f"{where} : grade_min inconnu « {v.get('grade_min')} »")
    if not v.get("hangeul"):
        warnings.append(f"{where} : hangeul vide")

for p in postures["postures"]:
    where = f"posture {p.get('id')}"
    need(p, ["id", "hangeul", "roman", "fr", "description", "grade_min", "pose"], where)
    if p.get("grade_min") not in grade_ids:
        errors.append(f"{where} : grade_min inconnu « {p.get('grade_min')} »")
    if p.get("pose") is None:
        warnings.append(f"{where} : pose non calibrée")

for n in numbers["numbers"]:
    where = f"nombre {n.get('value')}"
    need(n, ["value", "native", "sino"], where)
    for sys_ in ("native", "sino"):
        if not n.get(sys_, {}).get("hangeul") or not n.get(sys_, {}).get("roman"):
            errors.append(f"{where} : {sys_} incomplet")

unique(coupes["coupes"], "id", "coupes.json")
for c in coupes["coupes"]:
    where = f"coupe {c.get('id')}"
    need(c, ["id", "vocab", "description", "trajectoire", "etapes", "pose_source"], where)
    if c.get("vocab") not in vocab_ids:
        errors.append(f"{where} : vocabulaire inconnu « {c.get('vocab')} »")
    steps = c.get("etapes", [])
    if len([s for s in steps if not s.get("passage")]) < 2:
        errors.append(f"{where} : il faut au moins deux étapes visibles (départ, fin)")
    if steps and steps[-1].get("passage"):
        errors.append(f"{where} : la dernière étape ne peut pas être un passage")
    for i, st in enumerate(steps):
        pose = st.get("pose") or {}
        if not st.get("nom") or not isinstance(pose.get("bones"), dict):
            errors.append(f"{where} : étape {i} incomplète (nom, pose.bones)")
        if pose.get("skeleton") != "mannequin_v1":
            errors.append(f"{where} : étape {i} : squelette inattendu")
        if i > 0 and not (isinstance(st.get("duree"), (int, float)) and st["duree"] > 0):
            errors.append(f"{where} : étape {i} : « duree » doit être > 0")

unique(manuels["ouvrages"], "id", "manuels.json (ouvrages)")
book_ids = {b["id"] for b in manuels["ouvrages"]}
for f in manuels["formes"]:
    where = f"forme {f.get('id')}"
    need(f, ["id", "hanja", "hangeul", "fr", "ouvrage", "postures", "sequence", "verified"], where)
    if f.get("ouvrage") not in book_ids:
        errors.append(f"{where} : ouvrage inconnu « {f.get('ouvrage')} »")
    pids = unique(f["postures"], "id", where)
    for img in [f.get("schema")] + [p.get("gravure") for p in f["postures"]]:
        if img and not (ROOT / img.replace("res://", "")).is_file():
            errors.append(f"{where} : image absente {img}")
    used = set()
    for i, st in enumerate(f["sequence"], 1):
        if st.get("n") != i or not st.get("hanja") or not st.get("fr"):
            errors.append(f"{where} : temps {i} incomplet ou mal numéroté")
        for pid in st.get("postures", []):
            if pid not in pids:
                errors.append(f"{where} : temps {i} cite une posture inconnue « {pid} »")
            used.add(pid)
    for pid in pids - used:
        errors.append(f"{where} : la posture « {pid} » n'apparaît pas dans la séquence")
for l in manuels.get("liens", []):
    if l.get("posture") not in posture_ids:
        errors.append(f"manuels.json : lien vers une posture inconnue « {l.get('posture')} »")

for w in warnings:
    print("avertissement :", w)
for e in errors:
    print("ERREUR :", e)
print(f"{len(errors)} erreur(s), {len(warnings)} avertissement(s)")
sys.exit(1 if errors else 0)

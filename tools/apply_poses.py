#!/usr/bin/env python3
"""Reporte des poses dans data/postures.json en gardant sa mise en forme.

Entrée : un fichier JSON {"id_posture": {"pose": {...}, "pose_source": "..."}, ...}
— c'est le format exporté par l'éditeur de pose de l'appli (mode dev), qui le
copie dans le presse-papiers et l'enregistre dans user://pose_export.json.

Seuls les champs donnés sont remplacés (ou ajoutés juste avant "verified") ;
le reste du fichier est conservé octet pour octet. « verified » n'est jamais
modifié : une pose calibrée reste « à vérifier » tant qu'un sabeom-nim ne l'a
pas validée.

Usage : python3 tools/apply_poses.py export.json
"""
import json
import pathlib
import re
import sys

DATA = pathlib.Path(__file__).resolve().parent.parent / "data" / "postures.json"
DEC = json.JSONDecoder()


def compact(v) -> str:
    return json.dumps(v, ensure_ascii=False, separators=(", ", ": "))


def object_span(text: str, pid: str) -> tuple[int, int]:
    m = re.search(r'\{\s*"id":\s*"%s"' % re.escape(pid), text)
    if not m:
        raise SystemExit(f"posture inconnue : {pid}")
    _, end = DEC.raw_decode(text, m.start())
    return m.start(), end


def set_field(text: str, pid: str, key: str, value) -> str:
    start, end = object_span(text, pid)
    obj = text[start:end]
    m = re.search(r'"%s":\s*' % re.escape(key), obj)
    if m:
        _, vend = DEC.raw_decode(obj, m.end())
        obj = obj[:m.end()] + compact(value) + obj[vend:]
    else:
        v = re.search(r'"verified":', obj)
        if not v:
            raise SystemExit(f"{pid} : champ verified introuvable")
        obj = obj[:v.start()] + f'"{key}": {compact(value)}, ' + obj[v.start():]
    return text[:start] + obj + text[end:]


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    updates = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
    text = DATA.read_text(encoding="utf-8")
    for pid, fields in updates.items():
        for key in ("pose", "pose_source"):
            if key in fields:
                text = set_field(text, pid, key, fields[key])
    json.loads(text)  # le fichier doit rester du JSON valide
    DATA.write_text(text, encoding="utf-8")
    print(f"{len(updates)} posture(s) mise(s) à jour dans {DATA.relative_to(DATA.parent.parent)}")


if __name__ == "__main__":
    main()

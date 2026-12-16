#!/usr/bin/env python3
"""Écrit data/coupes.json à partir des poses calculées par tools/cut_lab.gd.

Les textes (description, sources, réserves) sont ici ; les noms coréens et le
grade viennent du vocabulaire (champ « vocab »), seule source de vérité.
« verified » reste false : estimations à faire valider par le sabeom-nim.

Usage : python3 tools/build_coupes.py poses.json
"""
import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC_JEONG = "cafe.daum.net/uwhkf « Jung Myen Bekki (정면베기) Front Straight Cut »"
TODO_NOM = "Trajectoire déduite du nom de la coupe (aucune description détaillée trouvée en ligne) : à confirmer en cours."

META = {
    "jeongmyeon_begi": {
        "vocab": "coupe_jeongmyeon",
        "description": "Coupe verticale, de haut en bas dans l'axe du corps. Le sabre monte au-dessus du front, lame le long du dos, puis descend en arc ; il s'arrête environ 15° sous l'horizontale, main gauche devant le ventre, bras légèrement fléchis.",
        "trajectoire": "Verticale, du dessus de la tête vers l'avant",
        "pose_source": "Estimation d'après " + SRC_JEONG + " (armé au-dessus du front, fin à ~15° sous la ceinture, coudes à ~45°) ; exécutée en ki-ma se comme à l'entraînement des débutants.",
    },
    "hoengdan_begi": {
        "vocab": "coupe_hoengdan",
        "description": "Coupe horizontale de droite à gauche, à hauteur d'épaule. Le sabre est armé sur le côté droit, le buste tourne avec la coupe.",
        "trajectoire": "Horizontale, de droite à gauche",
        "pose_source": "Estimation d'après le nom (횡단 : « traverser ») ; posture de base ki-ma se.",
        "todo": TODO_NOM,
    },
    "saseon_begi": {
        "vocab": "coupe_saseon",
        "description": "Coupe en diagonale à environ 45°, de l'épaule droite (en haut) vers la hanche gauche (en bas).",
        "trajectoire": "Diagonale descendante, de haut à droite vers bas à gauche",
        "pose_source": "Estimation d'après le nom (사선 : « ligne oblique ») ; posture de base ki-ma se.",
        "todo": TODO_NOM,
    },
    "ollyeo_begi": {
        "vocab": "coupe_ollyeo",
        "description": "Coupe montante en diagonale, de bas à gauche vers haut à droite.",
        "trajectoire": "Diagonale montante, de bas à gauche vers haut à droite",
        "pose_source": "Estimation d'après le nom (올려 : « en montant ») ; côté de départ supposé, posture de base ki-ma se.",
        "todo": TODO_NOM + " Côté de départ (gauche ou droite) à préciser.",
    },
    "naeryeo_begi": {
        "vocab": "coupe_naeryeo",
        "description": "Coupe descendante depuis une garde haute, sabre vertical à droite, vers l'avant et le bas.",
        "trajectoire": "Descendante, depuis la garde haute à droite",
        "pose_source": "Estimation d'après le nom (내려 : « en descendant ») ; armé inspiré de jo-cheon se, posture de base ki-ma se.",
        "todo": TODO_NOM + " Différence avec jeong-myeon begi à préciser.",
    },
}


def compact(v) -> str:
    return json.dumps(v, ensure_ascii=False, separators=(", ", ": "))


def main() -> None:
    poses = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
    vocab = {v["id"]: v for v in json.loads((ROOT / "data/vocab.json").read_text(encoding="utf-8"))["vocab"]}
    out = ['{',
           '  "_source": %s,' % compact("Noms : EUHGA, euhaidong.com/about/vocabulary. Jeong-myeon begi : cafe.daum.net/uwhkf, « Jung Myen Bekki (정면베기) Front Straight Cut »."),
           '  "_note": %s,' % compact("Chaque coupe est une suite d'étapes (poses du mannequin, même format que postures.json) jouée en animation. « passage » = étape intermédiaire qui guide l'arc de la lame, sans bouton. « duree » = secondes à vitesse 1×. Noms et grade : voir le vocabulaire (« vocab »). Poses calculées par tools/cut_lab.gd à partir de tools/coupes_cibles.json."),
           '  "coupes": [']
    items = []
    for cid, m in META.items():
        assert m["vocab"] in vocab, m["vocab"]
        lines = ['    {',
                 '      "id": %s,' % compact(cid),
                 '      "vocab": %s,' % compact(m["vocab"]),
                 '      "description": %s,' % compact(m["description"]),
                 '      "trajectoire": %s,' % compact(m["trajectoire"]),
                 '      "etapes": [']
        steps = []
        for st in poses[cid]:
            steps.append('        ' + compact(st))
        lines.append(",\n".join(steps))
        lines.append('      ],')
        lines.append('      "pose_source": %s,' % compact(m["pose_source"]))
        if "todo" in m:
            lines.append('      "todo": %s,' % compact(m["todo"]))
        lines.append('      "verified": false')
        lines.append('    }')
        items.append("\n".join(lines))
    out.append(",\n".join(items))
    out += ['  ]', '}', '']
    (ROOT / "data/coupes.json").write_text("\n".join(out), encoding="utf-8")
    print("data/coupes.json écrit :", len(items), "coupes")


main()

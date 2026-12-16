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
SRC_DAUM = "cafés Daum coréens (cafe.daum.net/cdyh, cafe.daum.net/isamurang)"
SRC_NZ = "haidonggumdo.nz « Basic Pattern »"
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
    "jwau_begi": {
        "vocab": "coupe_jwau",
        "description": "Deux coupes descendantes légèrement obliques, environ 15° à gauche puis 15° à droite de l'axe : elles dessinent un V devant le buste et s'arrêtent à hauteur du plexus. Le sabre repasse au-dessus de la tête entre les deux.",
        "trajectoire": "Deux obliques descendantes, gauche puis droite",
        "pose_source": "Estimation d'après " + SRC_NZ + " et " + SRC_DAUM + " (angles de 15°, arrêt au plexus) ; posture de base ki-ma se.",
    },
    "samdan_begi": {
        "vocab": "coupe_samdan",
        "description": "Trois coupes enchaînées sans s'arrêter : la coupe frontale, puis l'oblique gauche et l'oblique droite de jwa-woo begi.",
        "trajectoire": "Verticale, puis obliques gauche et droite",
        "pose_source": "Estimation d'après " + SRC_NZ + " et " + SRC_DAUM + " ; posture de base ki-ma se.",
    },
    "gwangja_begi": {
        "vocab": "coupe_gwangja",
        "description": "Le nom évoque le caractère 光 (« lumière »). Exercice de synthèse sur place : coupe frontale, obliques gauche et droite, coupe horizontale, puis deux coupes diagonales descendantes, chacune après avoir relevé le sabre au-dessus de la tête (en haut à droite, puis en haut à gauche), et retour en garde.",
        "trajectoire": "Enchaînement : verticale, obliques, horizontale, deux diagonales",
        "pose_source": "Estimation d'après " + SRC_NZ + " et " + SRC_DAUM + " ; posture de base ki-ma se.",
        "todo": "Les sources divergent sur l'ordre des deux diagonales (droite puis gauche ici, comme deux sources sur trois) : à confirmer en cours.",
    },
    "ieo_begi": {
        "vocab": "coupe_ieo",
        "description": "Depuis la posture naturelle : coupe frontale basse (vers la ligne du genou) en avançant d'un pas glissé, puis nouvelle coupe frontale sans interruption en revenant.",
        "trajectoire": "Deux verticales, en avançant puis en reculant",
        "pose_source": "Estimation d'après " + SRC_DAUM + " ; posture de base ja-yeon se, pas glissé d'environ 30 cm.",
        "todo": "Les sources divergent : deux coupes frontales avec un pas (choisi ici), ou une coupe vers l'avant puis une vers l'arrière en alternance. À confirmer en cours.",
    },
}


def compact(v) -> str:
    return json.dumps(v, ensure_ascii=False, separators=(", ", ": "))


def main() -> None:
    poses = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
    vocab = {v["id"]: v for v in json.loads((ROOT / "data/vocab.json").read_text(encoding="utf-8"))["vocab"]}
    out = ['{',
           '  "_source": %s,' % compact("Noms : EUHGA, euhaidong.com/about/vocabulary. Jeong-myeon begi : cafe.daum.net/uwhkf, « Jung Myen Bekki (정면베기) Front Straight Cut ». Jwa-woo, sam-dan, gwang-ja et i-eo begi : haidonggumdo.nz (Basic Pattern), cafe.daum.net/cdyh et cafe.daum.net/isamurang (descriptions reformulées)."),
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

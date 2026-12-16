# Dobo · 圖譜

Application Android **100 % hors-ligne** pour réviser seule le sabre coréen entre deux cours. Elle est optimisée pour tablette.

**Nom.** *Dobo* (圖譜) signifie « recueil illustré ». C'est le dernier mot du titre du *Muyedobotongji* (武藝圖譜通志, 1790), le manuel d'arts martiaux de Joseon dont l'application présente le sabre à deux mains. L'application ne porte le nom d'aucune école ni d'aucune fédération.

![Vocabulaire](docs/screenshots/vocab.png)

> **Contenu en cours de validation.** Toute entrée `verified: false` porte un badge « à vérifier » dans l'appli. Elle ne doit pas être prise pour une donnée officielle.

## Objectif

| Axe | Contenu | État |
|---|---|---|
| Grades | ordre des keup / dan, couleurs, programme, contenu à réviser pour le grade suivant | consultation : jalon (a) · mode grade : jalon (d) |
| Postures et gardes | 9 postures en 3D orbitable, transitions, fantôme, repères, éditeur de pose, quiz « quelle posture ? » | jalon (c) |
| Vocabulaire du dojang | salut, commandes, matériel, titres | jalon (a) |
| Chiffres coréens | natif (hana, dul…) et sino-coréen (il, i…), 1–10 (11–20 en option, à vérifier) | jalons (a) et (b) |

## Jalons

- [x] **(a) Vocabulaire, chiffres et fiches** : listes, détail avec prononciation, fiches à répétition espacée SM-2
- [x] **(b) Quiz, écoute et compte** : QCM reliés à la répétition espacée, écoute à rappels croissants, compte chronométré avec record, prononciation embarquée
- [x] **(c) Scène 3D** : dojang, mannequin articulé + mokgeom, 9 postures estimées, transitions 0,25×–1×, fantôme, repères, éditeur de pose, quiz « quelle posture ? »
- [x] **(c+) Manuels de 1790** : sabre à deux mains du *Muyedobotongji*, 15 gravures, séquence originale traduite, quiz
- [x] **(c+) Coupes animées** : 9 begi joués en 3D avec la trace de la lame (dont les enchaînements de base jwa-woo, sam-dan, gwang-ja et i-eo begi), quiz « quelle coupe ? »
- [x] **(c+) Pratiquantes réalistes** : 4 personnages en dobok noir au choix dans les Réglages, animés par les mêmes poses que le mannequin
- [ ] (d) Mode grade (passage blanche → jaune)
- [ ] (e) Export Android signé (APK + AAB)

## Modes de révision (onglet « Réviser »)

| Mode | Principe |
|---|---|
| Fiches | répétition espacée SM-2, 3 paquets (vocabulaire, chiffres natifs, sino-coréens), deux sens |
| Quiz | 10 QCM : coréen → sens, sens → coréen, écoute → sens, ou en 3D « quelle posture ? » / « quelle coupe ? ». Une réponse met à jour la fiche correspondante si elle est nouvelle ou due (pas de gonflement des intervalles par un quiz répété) |
| Écoute | tu entends le mot (sans le voir écrit) et tu choisis parmi 4 réponses. La réponse s'affiche ensuite avec son hangeul. Un mot raté revient 3 questions plus loin, jusqu'à être trouvé. Le score compte les bonnes réponses au premier essai |
| Compte | chrono 30 / 60 / 90 s : entendre un nombre et le taper, ou lire un nombre et choisir le coréen ; natif, sino-coréen ou les deux ; meilleur score gardé par réglage |

![Quiz](docs/screenshots/quiz_answer.png)

Le réglage **Nombres entraînés** (1–10 par défaut, 1–20 en option) s'applique à tous les modes. Les nombres 11 à 20 sont construits sur le modèle de 1–10 et marqués « à vérifier ».

## Thème

L'interface reprend l'esthétique d'un dojang coréen :
- **Fond :** encre (먹) avec une texture de papier hanji générée en code.
- **Panneaux :** laque sombre à filets de laiton, comme la garde du sabre.
- **Couleurs :** vermillon des temples (단청) pour l'accent, jade pour les réussites.
- **Titres :** chaque écran porte un mot coréen au pinceau (*Nanum Brush Script*) et un titre français à empattements (*Gowun Batang*), soulignés d'un trait de pinceau.
- **Marque :** un sceau rouge 圖譜 (*dobo*, « recueil illustré », dernier mot du titre du *Muyedobotongji* de 1790). À côté, 무예도보 (*Muye Dobo*, « recueil illustré des arts martiaux », début de ce titre) au pinceau. L'icône et l'écran de démarrage sont générés par `tools/make_brand.py`.

Le hangeul à apprendre reste en Noto Sans KR, pour la lisibilité. Les trois polices sont sous licence OFL.

![Accueil](docs/screenshots/home.png)

## Postures en 3D

![Postures](docs/screenshots/postures.png)

- **Mannequin articulé** construit en code. C'est une hiérarchie de pivots (bassin → cuisse → tibia → pied…), le principe du personnage de Règles vitales. Le mokgeom est attaché à la main droite.
- **Main gauche automatique.** En prise à deux mains, elle se place sur la poignée par cinématique inverse : seule la main droite se calibre.
- **Recalage au sol automatique.** Une pose ne décrit que des rotations.
- **Ceinture** à la couleur du grade actuel ; les ceintures bicolores (rouge-bleu, rouge-noir) ont deux bandes, rouge au-dessus du bleu, noir au-dessus du rouge.
- **Contrôles** : orbite au doigt, pincement pour zoomer, vues face / profil / dessus / 3/4, vitesse des transitions (1×, 0,5×, 0,25×).
- **Fantôme** : superpose une autre posture en bleu translucide pour comparer.
- **Repères** : angle de la lame par rapport à l'horizontale, empreintes des pieds, centre de gravité (point rouge) et répartition du poids entre les jambes.

### Pratiquantes réalistes

![Pratiquante](docs/screenshots/pratiquante_combattante.png)

Réglages › **Combattant 3D** remplace le mannequin de blocs par l'une des quatre pratiquantes en dobok noir. Le choix se fait **par l'image** : une vignette par personnage, sans libellé (`assets/pratiquantes/vignette_<id>.png`, rendues par `tools/vignettes.gd` avec le moteur de l'appli). La ceinture garde la couleur du grade.

- **Squelette calqué sur les pivots du mannequin.** Chaque modèle a un os par pivot, avec les mêmes noms (`upper_arm_R`, `shin_L`…). Les pivots prennent les mensurations du modèle, puis pilotent ses os à chaque image. Les poses, les coupes, la main gauche automatique, le recalage au sol et les repères restent donc les mêmes, quel que soit le personnage.
- **Membres redressés au chargement.** Les modèles sont exportés bras écartés ; le passage à la pose de repos du mannequin (bras le long du corps) est calculé une fois, dans `Mannequin._load_skin()`.
- **Mains refermées** autour de la poignée, **peau cachée sous le dobok supprimée** : environ 24 000 sommets et 2 Mo par modèle, un seul chargé à la fois. Le fantôme reste en blocs translucides, aux mensurations de la pratiquante.
- **Fabrication** (`tools/pratiquantes/`, Blender 5.3 en module Python et MPFB 2) : `build3.py` crée les corps depuis `chars.json`, `dress2.py` coud le dobok (veste croisée gauche sur droite, pantalon, col, parements, ceinture nouée), `export_glb.py` pose le squelette et exporte `assets/pratiquantes/<id>.glb` et ses mensurations (`<id>.json`). `render.py`, `portrait.py` et `posetest.py` servent aux rendus de contrôle.

Corps, peaux, cheveux, yeux, cils et sourcils : ressources MakeHuman Community sous licence CC0.

### Coupes (begi)

![Coupes](docs/screenshots/coupes_saseon.png)

Dans l'onglet Postures, la bascule **Coupes (begi)** liste les coupes : jeong-myeon, jwa-woo, sam-dan, hoengdan, gwang-ja et i-eo begi (blanche), puis saseon, ollyeo et naeryeo begi (jaune). Toucher une coupe la joue une fois : départ en ki-ma se, armé, puis la coupe. Un **ruban doré** montre la surface balayée par la lame. **Rejouer**, les boutons d'étape (Départ, Armé, Coupe) et la vitesse (0,25×–1×) servent à décortiquer le geste. Le quiz « quelle coupe ? » joue le mouvement en boucle.

`data/coupes.json` : chaque coupe renvoie à son entrée de vocabulaire (`vocab`, d'où viennent le nom coréen et le grade) et contient une suite d'**étapes** au format des poses ci-dessous. Une étape `"passage": true` guide l'arc de la lame sans bouton. `duree` est en secondes à 1×.

Les étapes de passage sont nombreuses (au plus 15° de lame entre deux) : sans elles, chaque articulation tourne par son plus court chemin et le sabre peut passer à travers le corps au lieu de passer au-dessus de la tête. Un test rejoue chaque coupe image par image et vérifie que la lame ne traverse ni le tronc, ni la tête, ni les jambes, et ne touche pas le sol.

**Jeong-myeon begi** est décrite en détail dans une source en ligne : armé au-dessus du front, lame le long du dos, fin à environ 15° sous l'horizontale, mains devant le ventre. **Jwa-woo, sam-dan, gwang-ja et i-eo begi** suivent les descriptions de haidonggumdo.nz (*Basic Pattern*) et de deux cafés Daum coréens, reformulées : obliques à 15°, arrêt au plexus, enchaînements. Pour gwang-ja (ordre des diagonales) et i-eo begi (deux coupes frontales avec un pas, ou avant puis arrière), les sources divergent : la fiche l'indique. I-eo begi part de ja-yeon se et se déplace (champ `racine` des cibles). Hoengdan, saseon, ollyeo et naeryeo begi restent **déduites de leur nom**. Toutes restent `verified: false`.

Pour recaler une coupe : modifier les cibles dans `tools/coupes_cibles.json` (position du poing droit, direction de la lame), puis
`godot --headless --path . -s tools/cut_lab.gd -- poses.json` et `python3 tools/build_coupes.py poses.json`.

### Manuels de 1790

![Manuels de 1790](docs/screenshots/manuels.png)

L'onglet Postures › **Manuels 1790** présente le sabre à deux mains (雙手刀 쌍수도, l'ancien « jangdo » de 1598) tel que le décrit le *Muyedobotongji* (武藝圖譜通志, 1790), manuel militaire de Joseon dont des écoles modernes de sabre coréen se réclament :

- **15 postures** : nom en hanja, hangeul, romanisation, sens proposé, et la **gravure de 1790** de chaque posture ;
- **la séquence en 30 temps** : texte original en chinois classique et traduction française, avec les gravures des postures citées ;
- **le schéma d'ensemble** (總圖), où chaque temps est dessiné et nommé ;
- **les quatre manuels** (1598, vers 1610, 1759, 1790) : date, compilateur, contenu.

Le quiz propose « Gravure → nom » et « Hanja → sens ». Les fiches de jo-cheon se et du faisan doré rappellent leur nom de 1790 (本國劒).

Textes et gravures de 1790 : domaine public. Le texte original est transcrit des scans de l'exemplaire de l'université de Tsukuba ; les gravures en sont découpées par `tools/extract_gravures.py`. Les traductions françaises sont un travail du projet, marquées « Traduction à relire ».

### Format d'une pose (`data/postures.json`)

```json
"pose": {"v": 1, "skeleton": "mannequin_v1", "grip": "two_hands",
         "bones": {"thigh.R": [50, 0, 0], "shin.R": [-50, 0, 0], "sword": [-50, -23, 0]}}
```

Les rotations sont en degrés, ordre Euler YXZ, et seuls les pivots qui s'écartent du repos sont listés.
- **Repère :** le mannequin regarde vers −Z, sa droite est +X.
- **Rotation X positive :** porte le membre vers l'avant.
- **`grip` :** `two_hands` place la main gauche automatiquement ; `right_hand` laisse le bras gauche libre.
- **`"pose": null` :** posture non calibrée, le badge « pas de 3D » s'affiche.

### Poses estimées : à vérifier

Les 9 poses actuelles sont des **estimations**. Elles combinent des sources en ligne : le club SMOC Haidong Gumdo (postures fondamentales), Kim Jeong Seong / Jinyoung Ssangkum Ryu (자연세, 대도세) et haidonggumdo.nz (Ji Ha Se). Chaque posture garde `verified: false` et un champ `pose_source`. `tools/pose_report.gd` mesure chaque pose : angle de lame, poids, portée de la main gauche.

![Poses estimées](docs/screenshots/poses_estimees.png)

### Calibrer une pose (éditeur, mode développeur)

1. Réglages : touche **5 fois** la ligne de version pour activer le mode développeur.
2. Onglet Postures : choisis la posture, puis **Éditer la pose**.
3. Choisis un pivot, règle X / Y / Z (curseur ou crans de 5° et 15°). Le fantôme bleu montre la pose de départ, et les contrôles de cohérence s'affichent en direct.
4. **Exporter la pose** : le JSON est copié dans le presse-papiers et ajouté à `user://pose_export.json`.
5. Sur l'ordinateur : `python3 tools/apply_poses.py pose_export.json`. Le script reporte les poses dans `data/postures.json` sans toucher au reste du fichier ni à `verified`.

![Éditeur](docs/screenshots/pose_editor.png)

## Installer l'appli sur la tablette

À chaque mise à jour de `main`, GitHub teste le projet et compile un APK (workflow `.github/workflows/android.yml`). L'APK est publié dans les [Releases](https://github.com/ellast-eu/dobo/releases).

1. Sur la tablette, ouvre la dernière Release et touche le fichier `.apk`.
2. La première fois, Android demande d'autoriser l'installation depuis le navigateur : accepte.
3. Pour mettre à jour, installe le nouvel APK par-dessus : la progression est conservée.

L'APK pèse environ 55 Mo (arm64 + armv7). Il ne demande aucune permission et fonctionne entièrement hors ligne.

**Version.** Les Réglages affichent « Version 0.6.0 (build N) ». Le numéro de version se trouve dans `project.godot` (`config/version`) et se relève à chaque jalon ou correctif notable. Le numéro de build est inscrit par GitHub au moment de la compilation : c'est celui de la Release `build-N`, et il sert aussi de `versionCode` Android. Une compilation locale affiche « build local ».

**Signature.** Tant que les secrets `ANDROID_CLE_B64` / `ANDROID_CLE_MDP` n'existent pas, les APK sont signés avec `android/cle-test.p12`. Cette clé de **test** est versionnée exprès (alias `dobo`, mot de passe `dobo-test`) et ses APK sont publiés en « pré-version ». Pour passer à ta propre clé, suis **[docs/SIGNATURE.md](docs/SIGNATURE.md)** : une commande (`./tools/creer_cle_android.sh`), une sauvegarde, puis une désinstallation unique de la version de test.

## Lancer le projet

1. Installer **Godot 4.7.2** (version standard, pas .NET) depuis <https://godotengine.org/download/archive/4.7.2-stable/>.
2. Ouvrir Godot, choisir *Importer*, sélectionner `project.godot`, puis appuyer sur **F5**.
   La fenêtre de bureau s'ouvre en 1280×800 (format paysage d'une tablette). Redimensionne-la en hauteur pour voir la mise en page portrait.

En ligne de commande :

```sh
godot --path .                                     # lancer l'appli
godot --headless --path . --import                 # (1re fois) importer les assets
godot --headless --path . -s tests/run_tests.gd    # tests (code retour 0 = OK)
python3 tools/validate_data.py                     # cohérence de data/*.json
```

Captures d'écran (sous Linux, il faut un affichage ; `xvfb-run` en fournit un virtuel) :

```sh
xvfb-run -s "-screen 0 1920x1200x24" godot --path . --resolution 1920x1200 \
  -s tools/screenshots.gd -- docs/screenshots
```

Pour exporter en local, il faut le SDK Android et les modèles d'export Godot 4.7.2. Le plus simple reste de laisser GitHub compiler (voir plus haut). L'AAB pour le Play Store sera traité au jalon (e).

## Structure

```
data/                 contenu = source de vérité (étendre, ne pas régénérer)
assets/fonts/         Noto Sans KR (sous-ensemble latin + hangeul + hanja des données, OFL)
assets/ui/            icône
assets/audio/         prononciations coréennes pré-générées (voir plus bas)
src/autoload/         ContentDB (données), Settings, ProgressStore (SRS), Tts (voix ko-KR)
src/srs/              SM2 (algorithme), Decks (paquets et séances)
src/quiz/             QuizFactory (QCM), RetryQueue (les erreurs reviennent dans la séance)
src/ui/               App (main.gd), UiKit (thème + composants), Items (affichage)
src/ui/screens/       accueil, vocabulaire, chiffres, grades, réviser (fiches, quiz, écoute, compte), réglages
src/ui/components/    DetailPanel, ChoiceGrid, DrillKit, PoseEditor
src/scene3d/          Mannequin (blocs ou pratiquante), Dojang, PoseView (caméra, transitions, coupes animées, fantôme, repères)
assets/pratiquantes/  quatre pratiquantes en dobok (.glb, CC0) et leurs mensurations
tests/                tests headless sans dépendance
tools/                validate_data.py, subset_font.py, screenshots.gd, generate_audio.py, fetch_voice.sh,
                      apply_poses.py, pose_report.gd, cut_lab.gd, build_coupes.py, extract_gravures.py, creer_cle_android.sh,
                      pratiquantes/ (fabrication des modèles 3D dans Blender)
docs/screenshots/     captures
```

Principes :
- **Aucun contenu martial dans le code.** Tout vient de `data/*.json` via `ContentDB`.
- L'interface est construite en GDScript (pas de scènes `.tscn` complexes), pour garder des diffs lisibles.
- Rendu **GL Compatibility** (Mali/Adreno de milieu de gamme). Base de mise en page 800×800, soit une échelle ×1,5 sur une tablette 1920×1200 dans les deux orientations.
- Données locales uniquement : `user://settings.cfg` et `user://progress.json`. Pas de réseau, pas de télémétrie, aucune permission Android.

## Contenu : format et sources

L'appli est **personnelle et indépendante** : elle n'est affiliée à aucune fédération ni association, ce que rappellent l'accueil et les Réglages. Les sources sont citées dans **Réglages › Crédits et sources** (texte tiré du champ `_source` de chaque fichier de données). Les écrans de postures et de coupes portent un avertissement de sécurité : repères de révision, pas un cours.

| Fichier | Source déclarée |
|---|---|
| `vocab.json` | EUHGA, euhaidong.com/about/vocabulary. **Hangeul ajouté** à partir de la romanisation, à faire valider par le sabeom-nim |
| `numbers.json` | EUHGA (romanisation EUHGA) |
| `postures.json` | noms EUHGA ; descriptions issues de manuels de clubs publics, à valider en cours |
| `manuels.json` | *Muyedobotongji* (1790), vol. 2, scans de l'université de Tsukuba ; version coréenne de 1790 transcrite (akorn.bab2min.pe.kr) ; dates : Encyclopédie de la culture coréenne |
| `coupes.json` | noms EUHGA (via le vocabulaire) ; jeong-myeon begi d'après une description publique, autres trajectoires estimées |
| `grades.json` | ordre, couleurs et niveaux vérifiés sur la documentation d'un club (document interne, non reproduit) : 9 keup en trois niveaux — *cho* (blanche, jaune, orange), *jung* (verte, bleue, rouge-bleu), *goh* (marron, rouge, rouge-noir) — puis 1er dan |

Règles de vérification :
- `verified` (par entrée) : `true` signifie que la romanisation et le sens viennent de la source déclarée.
- `_verification.hangeul: false` (dans `vocab.json`) : le hangeul de ce fichier n'est pas couvert par la source. L'appli affiche alors un badge « Hangeul à valider » sur la fiche. Passe ce champ à `true` une fois la liste validée en cours.
- Références de `a_reviser_pour_suivant` : un id de vocabulaire, un id de posture, ou `numbers:A-B`.
- Après avoir ajouté des hanja dans les données, relancer `tools/subset_font.py` pour les inclure dans la police.

## Prononciation coréenne

L'appli joue des **clips pré-générés** (`assets/audio/`, ~1,3 Mo) : elle n'a pas besoin qu'une voix coréenne soit installée sur la tablette. La synthèse Android ko-KR ne sert qu'en secours, pour un texte qui n'a pas encore de clip.

Les clips sont produits par la voix **Supertonic 3** via sherpa-onnx, le même moteur que Kotoba Michi. Le modèle (140 Mo) reste sur l'ordinateur et n'entre pas dans l'APK. Chaque texte a une version normale et une version lente.

```sh
./tools/fetch_voice.sh                                    # modèle dans .voice/ (une fois)
pip install "sherpa-onnx==2.0.1" soundfile numpy
python3 tools/generate_audio.py --voice 1                 # après chaque ajout de hangeul
godot --headless --path . --import                        # importe les nouveaux clips
```

La voix 1 a été retenue après un contrôle automatique : chaque clip est retranscrit par Whisper (reconnaissance vocale) et comparé au texte. C'est la seule voix sans faute sur l'échantillon de test. **Ce contrôle ne remplace pas l'oreille du sabeom-nim.** Le test `test_audio_clips` échoue si un texte coréen des données n'a pas de clip.

## Licence

Code : [MIT](LICENSE). Police : Noto Sans KR, SIL Open Font License 1.1 (`assets/fonts/OFL.txt`). Modèles 3D des pratiquantes : ressources MakeHuman Community (CC0), assemblées avec MPFB 2.

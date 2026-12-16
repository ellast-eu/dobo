class_name QuizFactory
extends RefCounted
## Génère des questions à choix multiples à partir du contenu.
## Fonctions pures : tout l'aléatoire passe par le RandomNumberGenerator fourni
## (graine fixe dans les tests).
##
## Une entrée de pool (Dictionary) :
##   srs_base  préfixe de clé SRS ("vocab:cmd_charyeot", "num_native:3")
##   ko, roman, fr      coréen, romanisation, réponse « sens » (ou chiffre)
##   speak, verified, group (catégorie / système, pour des distracteurs proches)
##   item      élément d'affichage complet (Items) pour le panneau de détail
##
## Une question :
##   mode, prompt, prompt_sub, speak, audio_only, choices[4], answer, entry, srs_key

const KO2FR := "ko2fr"  # lire le coréen, choisir le sens
const FR2KO := "fr2ko"  # lire le sens, choisir le coréen
const AUDIO2FR := "audio2fr"  # entendre, choisir le sens
const POSE2NAME := "pose2name"  # voir la posture en 3D, choisir son nom
const GRAV2NAME := "grav2name"  # voir une gravure de 1790, choisir le nom de la posture
const CUT2NAME := "cut2name"  # voir la coupe jouée en 3D, choisir son nom

const MODE_LABELS := {
	KO2FR: "Coréen → sens",
	FR2KO: "Sens → coréen",
	AUDIO2FR: "Écoute → sens",
	POSE2NAME: "Quelle posture ?",
	CUT2NAME: "Quelle coupe ?",
	GRAV2NAME: "Gravure → nom",
}
const N_CHOICES := 4


static func vocab_pool(scope_grade: String) -> Array:
	var pool := []
	for v in ContentDB.vocab:
		if v.hangeul == "":
			continue  # pas de question sur un hangeul manquant
		if scope_grade != "" and not ContentDB.is_at_or_below(v.grade_min, scope_grade):
			continue
		pool.append({
			"srs_base": "vocab:%s" % v.id,
			"ko": v.hangeul, "roman": v.roman, "fr": v.fr, "speak": v.hangeul,
			"verified": bool(v.verified), "group": v.cat,
			"item": Items.from_vocab(v),
		})
	return pool


## Postures qui ont une pose 3D (les autres ne peuvent pas être montrées).
static func posture_pool() -> Array:
	var pool := []
	for p in ContentDB.postures:
		if p.get("pose") == null:
			continue
		pool.append({
			"srs_base": "posture:%s" % p.id,
			"ko": p.hangeul, "roman": p.roman, "fr": "%s · %s" % [p.roman, p.fr], "speak": p.hangeul,
			"verified": bool(p.verified), "group": "posture", "pose": p.pose,
			"item": Items.from_posture(p),
		})
	return pool


## Postures des manuels de 1790. En GRAV2NAME, la réponse est le nom
## (hanja et hangeul) ; sinon le sens en français.
static func manual_pool(mode: String) -> Array:
	var pool := []
	for form in ContentDB.manual_forms():
		for p in form.postures:
			pool.append({
				"srs_base": "manuel:%s:%s" % [form.id, p.id],
				"ko": p.hanja, "roman": "%s · %s" % [p.hangeul, p.roman],
				"fr": "%s\n%s" % [p.hanja, p.hangeul] if mode == GRAV2NAME else p.fr,
				"speak": "", "verified": true, "group": form.id,  # nom tiré du texte de 1790
				"gravure": p.gravure, "item": Items.from_manual_posture(form, p),
			})
	return pool


## Coupes animées (data/coupes.json).
static func cut_pool() -> Array:
	var pool := []
	for c in ContentDB.cuts:
		pool.append({
			"srs_base": "cut:%s" % c.id,
			"ko": c.hangeul, "roman": c.roman, "fr": "%s · %s" % [c.roman, c.fr], "speak": c.hangeul,
			"verified": bool(c.verified), "group": "cut", "steps": c.etapes,
			"item": Items.from_cut(c),
		})
	return pool


## systems : ["native"], ["sino"] ou les deux. max_value -1 = réglage « numbers_max ».
static func number_pool(systems: Array, max_value: int = -1) -> Array:
	var pool := []
	for n in ContentDB.numbers_upto(max_value):
		for sys in systems:
			var s: Dictionary = n[sys]
			pool.append({
				"srs_base": "num_%s:%d" % [sys, int(n.value)],
				"ko": s.hangeul, "roman": s.roman, "fr": str(int(n.value)), "speak": s.hangeul,
				"verified": bool(n.verified), "group": sys, "value": int(n.value),
				"item": Items.from_number(n),
			})
	return pool


static func make_question(entry: Dictionary, pool: Array, mode: String, rng: RandomNumberGenerator) -> Dictionary:
	var want_fr := mode != FR2KO
	var answer_text: String = entry.fr if want_fr else entry.ko
	var choices := [answer_text]
	# Distracteurs : même groupe d'abord (plus difficile, plus utile), réponses distinctes.
	var same := []
	var other := []
	for e in pool:
		var t: String = e.fr if want_fr else e.ko
		if e == entry or t == answer_text:
			continue
		(same if e.group == entry.group else other).append(t)
	_shuffle(same, rng)
	_shuffle(other, rng)
	for t in same + other:
		if choices.size() >= N_CHOICES:
			break
		if not choices.has(t):
			choices.append(t)
	_shuffle(choices, rng)
	var q := {
		"mode": mode,
		"choices": choices,
		"answer": choices.find(answer_text),
		"entry": entry,
		"speak": entry.speak,
		"audio_only": mode == AUDIO2FR,
		"srs_key": "%s:%s" % [entry.srs_base, FR2KO if mode == FR2KO else KO2FR],
	}
	match mode:
		KO2FR:
			q.prompt = entry.ko
			q.prompt_sub = entry.roman
		FR2KO:
			q.prompt = entry.fr
			q.prompt_sub = ""
		AUDIO2FR:
			q.prompt = "Écoute…"
			q.prompt_sub = "Touche ▶ pour réentendre"
		POSE2NAME:
			q.prompt = "Quelle est cette posture ?"
			q.prompt_sub = "Tourne le mannequin du doigt"
			q.speak = ""
		GRAV2NAME:
			q.prompt = "Quelle est cette posture ?"
			q.prompt_sub = "Gravure de 1790, à droite"
			q.speak = ""
		CUT2NAME:
			q.prompt = "Quelle est cette coupe ?"
			q.prompt_sub = "Le mouvement tourne en boucle"
			q.speak = ""
	return q


## `count` questions. Ordre de priorité : fiches échues, puis jamais vues, puis le reste.
static func build_quiz(pool: Array, mode: String, count: int, rng: RandomNumberGenerator, today: int) -> Array:
	var due := []
	var fresh := []
	var rest := []
	for e in pool:
		var key := "%s:%s" % [e.srs_base, FR2KO if mode == FR2KO else KO2FR]
		if ProgressStore.is_new(key):
			fresh.append(e)
		elif ProgressStore.is_due(key, today):
			due.append(e)
		else:
			rest.append(e)
	for a in [due, fresh, rest]:
		_shuffle(a, rng)
	var picked: Array = (due + fresh + rest).slice(0, mini(count, pool.size()))
	_shuffle(picked, rng)
	var out := []
	for e in picked:
		out.append(make_question(e, pool, mode, rng))
	return out


## Note SRS d'une réponse de quiz : seulement si la fiche est nouvelle ou échue,
## pour qu'un quiz répété le même jour ne gonfle pas les intervalles.
static func should_record(srs_key: String, today: int) -> bool:
	if srs_key.begins_with("posture:") or srs_key.begins_with("cut:") or srs_key.begins_with("manuel:"):
		return false  # pas de fiches SRS pour la 3D (pour l'instant)
	return ProgressStore.is_new(srs_key) or ProgressStore.is_due(srs_key, today)


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp

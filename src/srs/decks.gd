class_name Decks
extends RefCounted
## Construit les paquets de fiches à partir de ContentDB, et les séances SRS.
##
## Une fiche (Dictionary) :
##   key        identifiant stable de progression (ex. "vocab:cmd_charyeot:ko2fr")
##   front, front_sub, back, back_sub   textes recto / verso
##   speak      texte coréen à prononcer
##   verified   false => badge « à vérifier »
##   item       élément d'affichage complet (voir Items) pour le panneau de détail

const VOCAB := "vocab"
const NATIVE := "num_native"
const SINO := "num_sino"
const KO2FR := "ko2fr"
const FR2KO := "fr2ko"

const DECK_LABELS := {
	VOCAB: "Vocabulaire",
	NATIVE: "Chiffres natifs",
	SINO: "Chiffres sino-coréens",
}


static func direction_label(deck: String, direction: String) -> String:
	var other := "Français" if deck == VOCAB else "Chiffre"
	return "Coréen → %s" % other if direction == KO2FR else "%s → Coréen" % other


## scope_grade : "" = tout ; sinon seulement ce qui est introduit jusqu'à ce grade.
static func build(deck: String, direction: String, scope_grade: String, show_roman: bool) -> Array:
	var cards := []
	if deck == VOCAB:
		for v in ContentDB.vocab:
			if scope_grade != "" and not ContentDB.is_at_or_below(v.grade_min, scope_grade):
				continue
			var ko: String = v.hangeul if v.hangeul != "" else v.roman
			var c := {
				"key": "vocab:%s:%s" % [v.id, direction],
				"speak": v.hangeul,
				"verified": bool(v.verified),
				"item": Items.from_vocab(v),
			}
			if direction == KO2FR:
				c.merge({"front": ko, "front_sub": v.roman if show_roman else "", "back": v.fr, "back_sub": "" if show_roman else v.roman})
			else:
				c.merge({"front": v.fr, "front_sub": "", "back": ko, "back_sub": v.roman})
			cards.append(c)
	else:
		var sys_key := "native" if deck == NATIVE else "sino"
		for n in ContentDB.numbers_upto():
			var s: Dictionary = n[sys_key]
			var c := {
				"key": "%s:%d:%s" % [deck, int(n.value), direction],
				"speak": s.hangeul,
				"verified": bool(n.verified),
				"item": Items.from_number(n),
			}
			if direction == KO2FR:
				c.merge({"front": s.hangeul, "front_sub": s.roman if show_roman else "", "back": str(int(n.value)), "back_sub": "" if show_roman else s.roman})
			else:
				c.merge({"front": str(int(n.value)), "front_sub": DECK_LABELS[deck], "back": s.hangeul, "back_sub": s.roman})
			cards.append(c)
	return cards


## Compte {due, new} pour un paquet.
static func stats(cards: Array, today: int) -> Dictionary:
	var due := 0
	var fresh := 0
	for c in cards:
		if ProgressStore.is_new(c.key):
			fresh += 1
		elif ProgressStore.is_due(c.key, today):
			due += 1
	return {"due": due, "new": fresh, "total": cards.size()}


## Séance : toutes les fiches échues + au plus `new_limit` nouvelles.
## Les nouvelles sont CHOISIES dans l'ordre des données (on commence par ce qui
## est introduit le plus tôt), mais la séance est PRÉSENTÉE dans un ordre
## aléatoire : sinon les chiffres sortent 1, 2, 3… et la position trahit la réponse.
static func session(cards: Array, today: int, new_limit: int) -> Array:
	var due := []
	var fresh := []
	for c in cards:
		if ProgressStore.is_new(c.key):
			if fresh.size() < new_limit:
				fresh.append(c)
		elif ProgressStore.is_due(c.key, today):
			due.append(c)
	var out := due + fresh
	out.shuffle()
	return out

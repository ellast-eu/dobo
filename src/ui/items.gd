class_name Items
extends RefCounted
## Convertit les entrées de données en « éléments d'affichage » pour le panneau
## de détail. Clés possibles :
##   big, sub, fr        titre (hangeul ou nombre), romanisation, sens
##   speak               texte coréen à prononcer (vide = pas de bouton)
##   verified            false => badge « à vérifier »
##   flags               avertissements supplémentaires (Array[String])
##   swatch              couleur de ceinture (Color)
##   sections            [{title, big?, sub?, speak?, lines?: Array[String]}]
##   lead                texte principal (description), en clair
##   notes               lignes de texte libre (sources, remarques)


static func from_vocab(v: Dictionary) -> Dictionary:
	var flags := []
	if not ContentDB.hangeul_verified("vocab.json") and v.hangeul != "":
		flags.append("Hangeul à valider par le sabeom-nim")
	if v.hangeul == "":
		flags.append("Hangeul manquant")
	if v.has("todo"):
		flags.append(str(v.todo))
	var g := ContentDB.grade(v.grade_min)
	return {
		"big": v.hangeul if v.hangeul != "" else v.roman,
		"sub": v.roman,
		"fr": v.fr,
		"speak": v.hangeul,
		"verified": bool(v.verified),
		"flags": flags,
		"notes": [
			"%s · introduit à la %s" % [ContentDB.category_label(v.cat), str(g.get("fr", v.grade_min)).to_lower()],
		],
	}


static func from_number(n: Dictionary) -> Dictionary:
	return {
		"big": str(int(n.value)),
		"verified": bool(n.verified),
		"flags": [str(n.todo)] if n.has("todo") else [],
		"sections": [
			{"title": "Natif — pour compter", "big": n.native.hangeul, "sub": n.native.roman, "speak": n.native.hangeul},
			{"title": "Sino-coréen — nombres en tant que tels", "big": n.sino.hangeul, "sub": n.sino.roman, "speak": n.sino.hangeul},
		],
		"notes": [ContentDB.note_of("numbers.json")],
	}


static func from_posture(p: Dictionary) -> Dictionary:
	var flags := []
	if p.get("pose") == null:
		flags.append("Pose 3D non calibrée")
	elif not bool(p.verified):
		flags.append("Pose 3D estimée")
	return {
		"big": p.hangeul,
		"sub": p.roman + ("  ·  " + p.hanja if p.has("hanja") else ""),
		"fr": p.fr,
		"speak": p.hangeul,
		"verified": bool(p.verified),
		"flags": flags,
		"lead": p.description,
		"sections": _manual_link_section(p.id),
		# Sources : Réglages › Crédits.
	}


static func _manual_link_section(posture_id: String) -> Array:
	var l := ContentDB.manual_link(posture_id)
	if l.is_empty():
		return []
	return [{"title": "Dans les manuels de 1790", "big": l.hanja, "sub": l.forme, "lines": [l.texte]}]


# --- Manuels de Joseon -------------------------------------------------------

static func from_manual_posture(form: Dictionary, p: Dictionary) -> Dictionary:
	var times := []
	for st in form.sequence:
		if p.id in st.postures:
			times.append(str(int(st.n)))
	var first := {}
	for st in form.sequence:
		if p.id in st.postures:
			first = st
			break
	return {
		"big": p.hanja,
		"sub": "%s  ·  %s" % [p.hangeul, p.roman],
		"fr": p.fr,
		# Le nom en hanja vient du texte de 1790 ; seule la traduction reste à relire.
		"flags": [] if bool(p.verified) else ["Traduction à relire"],
		"image": p.gravure,
		"image_caption": "Gravure de 1790 (%s %s, posture %d)" % [form.hanja, form.hangeul, int(p.ordre)],
		"sections": [
			{"title": "Dans la séquence", "lines": ["Temps " + ", ".join(times) + " sur %d." % form.sequence.size()]},
			{"title": "Première apparition (temps %d)" % int(first.n), "text": first.hanja, "lines": [first.fr]},
		],
	}


static func from_manual_step(form: Dictionary, st: Dictionary) -> Dictionary:
	var images := []
	for pid in st.postures:
		var p := ContentDB.manual_posture(form, pid)
		images.append({"path": p.gravure, "label": "%s\n%s" % [p.hanja, p.hangeul]})
	return {
		"big": "%s  %d / %d" % [form.hanja, int(st.n), form.sequence.size()],
		"fr": st.fr,
		"flags": [] if bool(form.verified) else ["Traduction à relire"],
		"images": images,
		"sections": [{"title": "Texte de 1790", "text": st.hanja}],
	}


static func from_manual_book(b: Dictionary) -> Dictionary:
	return {
		"big": b.hanja,
		"sub": "%s  ·  %s" % [b.hangeul, b.roman],
		"fr": b.annee,
		"lead": b.contenu,
		"sections": [{"title": "Compilé par", "lines": [b.compilateur]}],
		"notes": [b.get("note", "")],
	}


static func from_manual_form(form: Dictionary) -> Dictionary:
	var book := ContentDB.manual_book(form.ouvrage)
	return {
		"big": form.hanja,
		"sub": "%s  ·  %s" % [form.hangeul, form.roman],
		"fr": form.fr,
		"lead": form.description,
		"image": form.schema,
		"image_caption": "Schéma d'ensemble (總圖) : chaque temps dessiné et nommé. Se lit de droite à gauche, de haut en bas.",
		"sections": [{"title": "Source", "lines": [
			"%s %s (%s), volume %d" % [book.get("hanja", ""), book.get("hangeul", ""), book.get("annee", ""), int(form.volume)],
			"Ancien nom : " + str(form.ancien_nom),
			"%d postures, %d temps" % [form.postures.size(), form.sequence.size()]]}],
	}


static func from_cut(c: Dictionary) -> Dictionary:
	var flags := ["Mouvement 3D estimé"]
	if c.has("todo"):
		flags.append(str(c.todo))
	var steps := []
	for st in c.etapes:
		if not bool(st.get("passage", false)):
			steps.append(str(st.nom))
	return {
		"big": c.hangeul,
		"sub": c.roman,
		"fr": c.fr,
		"speak": c.hangeul,
		"verified": bool(c.verified),
		"flags": flags,
		"lead": c.description,
		"sections": [{"title": "Trajectoire", "lines": [str(c.trajectoire), "Étapes : " + " → ".join(steps)]}],
		# Sources : Réglages › Crédits.
	}


static func from_grade(g: Dictionary) -> Dictionary:
	var sections := []
	sections.append({
		"title": "Programme d'examen",
		"lines": [str(g.programme_examen) if g.get("programme_examen") != null else "Non renseigné."],
	})
	var refs: Array = g.get("a_reviser_pour_suivant", [])
	if not refs.is_empty():
		var lines := []
		for ref in refs:
			for r in ContentDB.resolve_ref(ref):
				lines.append(_ref_line(r))
		var nxt := ContentDB.next_grade(g.id)
		sections.append({"title": "À réviser pour la %s" % str(nxt.get("fr", "suite")).to_lower(), "lines": lines})
	var flags := []
	if g.has("todo"):
		flags.append(str(g.todo))
	return {
		"big": g.fr,
		"sub": "Keup (grade de couleur)" if g.type == "keup" else "Dan",
		"swatch": Color(g.couleur_hex),
		"verified": bool(g.verified),
		"flags": flags,
		"sections": sections,
		"notes": [ContentDB.note_of("grades.json")],
	}


static func _ref_line(r: Dictionary) -> String:
	var d: Dictionary = r.data
	var mark := "" if bool(d.get("verified", false)) else "  (à vérifier)"
	match r.kind:
		"number":
			return "%d — %s / %s" % [int(d.value), d.native.roman, d.sino.roman]
		_:
			var ko: String = d.hangeul if d.hangeul != "" else d.roman
			return "%s  %s — %s%s" % [ko, d.roman, d.fr, mark]

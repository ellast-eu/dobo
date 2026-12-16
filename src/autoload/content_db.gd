extends Node
## Charge et indexe le contenu de data/*.json.
## Aucun contenu martial n'est codé en dur : tout vient des fichiers de données.

const DATA_DIR := "res://data/"
const CATEGORY_LABELS := {
	"titres": "Titres",
	"commandes": "Commandes",
	"coupes": "Coupes et techniques",
	"deplacements": "Déplacements",
	"materiel": "Matériel",
	"politesse": "Politesse",
}

var grades: Array = []
var vocab: Array = []
var postures: Array = []
var numbers: Array = []
## Coupes animées (data/coupes.json), complétées à la lecture par le nom
## coréen, la romanisation, le sens et le grade de leur entrée de vocabulaire.
var cuts: Array = []
## Manuels de Joseon (data/manuels.json) : ouvrages, formes anciennes, liens.
var manuals: Dictionary = {}
## Clés commençant par « _ » de chaque fichier (_source, _note, _verification…).
var meta := {}
var errors := PackedStringArray()

var _grade_by_id := {}
var _vocab_by_id := {}
var _posture_by_id := {}
var _number_by_value := {}
var _cut_by_id := {}


func _ready() -> void:
	load_all()
	for e in errors:
		push_error("ContentDB : " + e)


func load_all(dir: String = DATA_DIR) -> void:
	errors.clear()
	meta.clear()
	grades = _read(dir, "grades.json").get("grades", [])
	grades.sort_custom(func(a, b): return int(a.ordre) < int(b.ordre))
	vocab = _read(dir, "vocab.json").get("vocab", [])
	postures = _read(dir, "postures.json").get("postures", [])
	numbers = _read(dir, "numbers.json").get("numbers", [])
	_grade_by_id = _index(grades, "id")
	_vocab_by_id = _index(vocab, "id")
	cuts = []
	for c in _read(dir, "coupes.json").get("coupes", []):
		var v: Dictionary = _vocab_by_id.get(str(c.get("vocab", "")), {})
		if v.is_empty():
			errors.append("coupes.json : vocabulaire inconnu « %s »" % c.get("vocab", ""))
			continue
		for k in ["hangeul", "roman", "fr", "grade_min"]:
			c[k] = v[k]
		cuts.append(c)
	_cut_by_id = _index(cuts, "id")
	manuals = _read(dir, "manuels.json")
	_posture_by_id = _index(postures, "id")
	_number_by_value.clear()
	for n in numbers:
		_number_by_value[int(n.value)] = n


# --- Grades ---------------------------------------------------------------

func grade(id: String) -> Dictionary:
	return _grade_by_id.get(id, {})


## Rang du grade (1 = blanche). Un id inconnu est classé après tous les grades.
func grade_order(id: String) -> int:
	return int(_grade_by_id[id].ordre) if _grade_by_id.has(id) else 999


func default_grade_id() -> String:
	return str(meta.get("grades.json", {}).get("current_grade", ""))


func current_grade_id() -> String:
	var chosen := str(Settings.get_value("current_grade"))
	return chosen if _grade_by_id.has(chosen) else default_grade_id()


func next_grade(id: String) -> Dictionary:
	var order := grade_order(id)
	for g in grades:
		if int(g.ordre) == order + 1:
			return g
	return {}


## Vrai si un élément introduit à `grade_min` est au programme de `grade_id`.
func is_at_or_below(grade_min: String, grade_id: String) -> bool:
	return grade_order(grade_min) <= grade_order(grade_id)


# --- Entrées --------------------------------------------------------------

func vocab_item(id: String) -> Dictionary:
	return _vocab_by_id.get(id, {})


func posture(id: String) -> Dictionary:
	return _posture_by_id.get(id, {})


func manual_forms() -> Array:
	return manuals.get("formes", [])


func manual_form(id: String) -> Dictionary:
	for f in manual_forms():
		if f.id == id:
			return f
	return {}


func manual_books() -> Array:
	return manuals.get("ouvrages", [])


func manual_book(id: String) -> Dictionary:
	for b in manual_books():
		if b.id == id:
			return b
	return {}


## Posture ancienne d'une forme, par id.
func manual_posture(form: Dictionary, id: String) -> Dictionary:
	for p in form.get("postures", []):
		if p.id == id:
			return p
	return {}


## Lien entre une posture actuelle et un nom attesté en 1790 (vide s'il n'y en a pas).
func manual_link(posture_id: String) -> Dictionary:
	for l in manuals.get("liens", []):
		if l.posture == posture_id:
			return l
	return {}


func cut(id: String) -> Dictionary:
	return _cut_by_id.get(id, {})


## Coupe animée associée à une entrée de vocabulaire (vide s'il n'y en a pas).
func cut_for_vocab(vocab_id: String) -> Dictionary:
	for c in cuts:
		if c.vocab == vocab_id:
			return c
	return {}


func number(value: int) -> Dictionary:
	return _number_by_value.get(value, {})


## Nombres de 1 à `max_value` (réglage « numbers_max » par défaut).
func numbers_upto(max_value: int = -1) -> Array:
	if max_value < 0:
		max_value = int(Settings.get_value("numbers_max"))
	return numbers.filter(func(n): return int(n.value) <= max_value)


func vocab_categories() -> Array:
	var cats := []
	for v in vocab:
		if not cats.has(v.cat):
			cats.append(v.cat)
	return cats


func category_label(cat: String) -> String:
	return CATEGORY_LABELS.get(cat, cat.capitalize())


## Vrai sauf si le fichier déclare explicitement « _verification.hangeul: false ».
func hangeul_verified(file: String) -> bool:
	return bool(meta.get(file, {}).get("_verification", {}).get("hangeul", true))


func source_of(file: String) -> String:
	return str(meta.get(file, {}).get("_source", ""))


## Niveau d'un grade : « Cho keup · débutant », « Jung keup · intermédiaire »…
func level_label(g: Dictionary) -> String:
	var levels: Dictionary = meta.get("grades.json", {}).get("_niveaux", {})
	var fallback := "Keup (grade de couleur)" if g.get("type", "") == "keup" else "Dan"
	return str(levels.get(g.get("niveau", ""), fallback))


func note_of(file: String) -> String:
	return str(meta.get(file, {}).get("_note", ""))


## Résout une référence de « a_reviser_pour_suivant ».
## Formes acceptées : id de vocabulaire, id de posture, « numbers:A-B ».
## Renvoie une liste de {kind: "vocab"|"posture"|"number", data: Dictionary}.
func resolve_ref(ref: String) -> Array:
	if ref.begins_with("numbers:"):
		var bounds := ref.trim_prefix("numbers:").split("-")
		var out := []
		if bounds.size() == 2:
			for v in range(int(bounds[0]), int(bounds[1]) + 1):
				if _number_by_value.has(v):
					out.append({"kind": "number", "data": _number_by_value[v]})
		return out
	if _vocab_by_id.has(ref):
		return [{"kind": "vocab", "data": _vocab_by_id[ref]}]
	if _posture_by_id.has(ref):
		return [{"kind": "posture", "data": _posture_by_id[ref]}]
	return []


# --- Interne --------------------------------------------------------------

func _read(dir: String, file: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(dir + file)
	if text.is_empty():
		errors.append("%s illisible (%s)" % [file, error_string(FileAccess.get_open_error())])
		return {}
	var json := JSON.new()
	if json.parse(text) != OK:
		errors.append("%s ligne %d : %s" % [file, json.get_error_line(), json.get_error_message()])
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		errors.append("%s : la racine doit être un objet" % file)
		return {}
	var data: Dictionary = json.data
	var m := {}
	for k in data:
		if str(k).begins_with("_") or k == "current_grade":
			m[k] = data[k]
	meta[file] = m
	return data


func _index(items: Array, key: String) -> Dictionary:
	var d := {}
	for it in items:
		d[str(it.get(key))] = it
	return d

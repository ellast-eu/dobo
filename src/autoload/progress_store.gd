extends Node
## Progression de répétition espacée, stockée localement (user://progress.json).
## Une carte = une clé (« vocab:cmd_charyeot:ko2fr ») -> état SM-2.

signal progress_changed

const PATH := "user://progress.json"
const FORMAT_VERSION := 1

var path := PATH
var _cards := {}
var _records := {}  # meilleurs scores des modes chronométrés


func _ready() -> void:
	load_file()


func load_file(p: String = PATH) -> void:
	path = p
	_cards.clear()
	_records.clear()
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) == TYPE_DICTIONARY and typeof(data.get("cards")) == TYPE_DICTIONARY:
		_cards = data.cards
		if typeof(data.get("records")) == TYPE_DICTIONARY:
			_records = data.records
	else:
		push_warning("Progression illisible, ignorée : " + path)


func save_file() -> void:
	# Écriture atomique : fichier temporaire puis renommage.
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible : " + error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify({"version": FORMAT_VERSION, "cards": _cards, "records": _records}, "\t"))
	f.close()
	DirAccess.rename_absolute(tmp, path)


func card(key: String) -> Dictionary:
	return _cards.get(key, {})


func is_new(key: String) -> bool:
	return not _cards.has(key)


func is_due(key: String, today: int) -> bool:
	return _cards.has(key) and int(_cards[key].get("due", 0)) <= today


func record(key: String, quality: int, today: int = SM2.today()) -> Dictionary:
	var state := SM2.review(card(key), quality, today)
	_cards[key] = state
	save_file()
	progress_changed.emit()
	return state


func best(mode: String) -> int:
	return int(_records.get(mode, 0))


## Enregistre un score ; renvoie true si c'est un nouveau record.
func submit_score(mode: String, score: int) -> bool:
	if score <= best(mode):
		return false
	_records[mode] = score
	save_file()
	return true


func reset() -> void:
	_cards.clear()
	_records.clear()
	save_file()
	progress_changed.emit()

extends Node
## Préférences locales de l'utilisatrice, stockées dans user://settings.cfg.

signal changed(key: String)

const PATH := "user://settings.cfg"
const SECTION := "prefs"
const DEFAULTS := {
	"current_grade": "",  # "" = valeur « current_grade » de data/grades.json
	"slow_voice": false,  # prononciation lente
	"show_roman": true,  # romanisation visible sur le recto des fiches
	"new_cards_per_session": 10,
	"numbers_max": 10,  # nombres entraînés : 1–10 (priorité) ou 1–20
	"combattant": "mannequin",  # apparence en 3D : mannequin ou une pratiquante (Mannequin.SKINS)
	"dev_mode": false,  # éditeur de pose (5 touches sur la ligne de version)
}

var _cfg := ConfigFile.new()


func _ready() -> void:
	# Absent au premier lancement : on garde les valeurs par défaut.
	_cfg.load(PATH)


func get_value(key: String) -> Variant:
	return _cfg.get_value(SECTION, key, DEFAULTS.get(key))


func set_value(key: String, value: Variant) -> void:
	_cfg.set_value(SECTION, key, value)
	_cfg.save(PATH)
	changed.emit(key)

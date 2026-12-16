extends Node
## Prononciation coréenne.
## 1. Clips embarqués (assets/audio/, voix Supertonic 3 pré-générée par
##    tools/generate_audio.py) : marchent sans voix système installée.
## 2. Secours : synthèse vocale du système (TextToSpeech d'Android, ko-KR),
##    pour un texte sans clip (contenu ajouté sans relancer la génération).
## 3. Rien de disponible : signal `unavailable`, l'interface explique quoi faire.

signal unavailable(text: String)

const MANIFEST := "res://assets/audio/manifest.json"
const SYSTEM_RATE := {false: 1.0, true: 0.7}

var voice_id := ""  # voix système ko-KR, "" si absente
var manifest := {}
var _clips := {}
var _player: AudioStreamPlayer


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	add_child(_player)
	var data = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if typeof(data) == TYPE_DICTIONARY:
		manifest = data
		_clips = data.get("clips", {})
	refresh()


func refresh() -> void:
	voice_id = ""
	if DisplayServer.get_name() == "headless":
		return
	var ids := DisplayServer.tts_get_voices_for_language("ko")
	if not ids.is_empty():
		voice_id = ids[0]


func has_clip(text: String) -> bool:
	return _clips.has(text.strip_edges())


func clip_count() -> int:
	return _clips.size()


func system_available() -> bool:
	return voice_id != ""


func available() -> bool:
	return not _clips.is_empty() or system_available()


func speak(text: String) -> bool:
	text = text.strip_edges()
	if text.is_empty():
		return false
	var slow := bool(Settings.get_value("slow_voice"))
	if _clips.has(text):
		var entry: Dictionary = _clips[text]
		var path: String = entry.get("lent" if slow else "normal", entry.get("normal", ""))
		var stream: AudioStream = load(path) if path != "" else null
		if stream:
			if system_available():
				DisplayServer.tts_stop()
			_player.stream = stream
			_player.play()
			return true
	if not system_available():
		refresh()  # la voix a pu être installée depuis le lancement
	if not system_available():
		unavailable.emit(text)
		return false
	_player.stop()
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, voice_id, 80, 1.0, SYSTEM_RATE[slow])
	return true

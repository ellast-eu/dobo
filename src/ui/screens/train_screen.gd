extends Screen
## Onglet « Réviser » : regroupe les modes d'entraînement pour que la barre
## de navigation tienne sur tablette, en paysage comme en portrait.

const MODES := [
	{"id": "cards", "label": "Fiches", "path": "res://src/ui/screens/cards_screen.gd"},
	{"id": "quiz", "label": "Quiz", "path": "res://src/ui/screens/quiz_screen.gd"},
	{"id": "listen", "label": "Écoute", "path": "res://src/ui/screens/listen_screen.gd"},
	{"id": "count", "label": "Compte", "path": "res://src/ui/screens/count_screen.gd"},
]

var _host: MarginContainer
var _chips: HFlowContainer
var current: Screen


func _ready() -> void:
	var opts := []
	for m in MODES:
		opts.append([m.id, m.label])
	_chips = DrillKit.chip_row(opts, app.train_mode, show_mode)
	add_child(_chips)
	add_child(HSeparator.new())
	_host = MarginContainer.new()
	_host.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_host)
	show_mode(app.train_mode)


func show_mode(id: String) -> void:
	for m in MODES:
		if m.id != id:
			continue
		if current:
			current.queue_free()
		app.train_mode = id
		app.detail.show_placeholder()
		app.pose_view.stop_sequence()
		current = load(m.path).new()
		current.app = app
		app.set_panels(current.uses_detail, current.uses_3d)
		_host.add_child(current)
		for i in MODES.size():
			(_chips.get_child(i) as Button).set_pressed_no_signal(MODES[i].id == id)
		return

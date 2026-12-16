extends Screen
## Mode compte, chronométré.
## « Entendre → taper » : l'appli prononce un nombre coréen, on touche le chiffre.
## « Lire → choisir » : l'appli affiche un chiffre et son système, on choisit le coréen.
## Le meilleur score de chaque combinaison est gardé localement.

const DIRS := [["hear", "Entendre → taper"], ["read", "Lire → choisir"]]
const SYSTEMS := [["native", "Natif"], ["sino", "Sino-coréen"], ["both", "Les deux"]]
const DURATIONS := [[30, "30 s"], [60, "60 s"], [90, "90 s"]]
const PAUSE_OK := 0.35
const PAUSE_BAD := 1.2

var _dir := "hear"
var _system := "native"
var _duration := 60

var _rng := RandomNumberGenerator.new()
var _pool: Array = []
var _running := false
var _left := 0.0
var _score := 0
var _errors: Array = []
var _entry: Dictionary
var _last_value := -1
var _locked := false

var _host: VBoxContainer
var _time_bar: ProgressBar
var _time_label: Label
var _score_label: Label
var _area: VBoxContainer


func _init() -> void:
	super()
	uses_detail = false


func _ready() -> void:
	_rng.randomize()
	_host = UiKit.vbox(14)
	_host.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_host)
	_show_setup()


func _record_key() -> String:
	return "compte:%s:%s:%d:%d" % [_dir, _system, _duration, int(Settings.get_value("numbers_max"))]


# --- Réglage --------------------------------------------------------------

func _show_setup() -> void:
	_running = false
	UiKit.clear(_host)
	var c := DrillKit.setup_form(_host)
	c.add_child(UiKit.label(ContentDB.note_of("numbers.json"), 17, UiKit.MUTED, false, true))
	c.add_child(DrillKit.option_row("Exercice", DrillKit.chip_row(DIRS, _dir, func(v):
		_dir = v
		_show_setup())))
	c.add_child(DrillKit.option_row("Système", DrillKit.chip_row(SYSTEMS, _system, func(v):
		_system = v
		_show_setup())))
	c.add_child(DrillKit.option_row("Nombres", DrillKit.chip_row([[10, "1 à 10"], [20, "1 à 20 (à vérifier)"]], int(Settings.get_value("numbers_max")), func(v):
		Settings.set_value("numbers_max", v)
		_show_setup())))
	c.add_child(DrillKit.option_row("Durée", DrillKit.chip_row(DURATIONS, _duration, func(v):
		_duration = v
		_show_setup())))
	var best := ProgressStore.best(_record_key())
	c.add_child(UiKit.label("Record : %d" % best if best > 0 else "Pas encore de record pour ce réglage.", 20, UiKit.GOLD))
	# Bouton fixe sous la zone défilante : toujours visible.
	var start := UiKit.button("Go !", 26, 76)
	start.pressed.connect(_begin)
	_host.add_child(start)


func _begin() -> void:
	_pool = QuizFactory.number_pool(["native", "sino"] if _system == "both" else [_system])
	_score = 0
	_errors.clear()
	_left = _duration
	_last_value = -1
	UiKit.clear(_host)
	app.detail.show_placeholder()

	var top := UiKit.hbox(12)
	var stop := UiKit.button("Arrêter", 18, 56)
	stop.custom_minimum_size.x = 120
	stop.pressed.connect(_finish)
	top.add_child(stop)
	_time_bar = ProgressBar.new()
	_time_bar.max_value = _duration
	_time_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_time_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	_time_bar.custom_minimum_size.y = 14
	top.add_child(_time_bar)
	_time_label = UiKit.label("", 26, UiKit.TEXT, true)
	_time_label.custom_minimum_size.x = 70
	top.add_child(_time_label)
	_score_label = UiKit.label("", 26, UiKit.GOLD, true)
	top.add_child(_score_label)
	_host.add_child(top)

	_area = UiKit.vbox(14)
	_area.size_flags_vertical = SIZE_EXPAND_FILL
	_host.add_child(_area)
	_running = true
	_refresh_header()
	_ask()


func _process(delta: float) -> void:
	if not _running:
		return
	_left -= delta
	_refresh_header()
	if _left <= 0.0:
		_finish()


func _refresh_header() -> void:
	_time_bar.value = maxf(_left, 0.0)
	_time_label.text = "%d s" % ceili(maxf(_left, 0.0))
	_score_label.text = "%d" % _score


# --- Questions ------------------------------------------------------------

func _ask() -> void:
	if not _running:
		return
	_locked = false
	# Jamais deux fois le même nombre de suite.
	var e: Dictionary
	for _i in 20:
		e = _pool[_rng.randi_range(0, _pool.size() - 1)]
		if e.value != _last_value:
			break
	_entry = e
	_last_value = e.value
	UiKit.clear(_area)
	if _dir == "hear":
		_ask_hear()
	else:
		_ask_read()


func _ask_hear() -> void:
	var p := DrillKit.prompt_card("?", "", _entry.verified, "Quel nombre entends-tu ?")
	p.size_flags_vertical = SIZE_FILL
	_area.add_child(p)
	_area.add_child(DrillKit.listen_button(_entry.speak, "▶  Réécouter"))
	var pad := GridContainer.new()
	pad.columns = 5
	pad.add_theme_constant_override("h_separation", 10)
	pad.add_theme_constant_override("v_separation", 10)
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	var values := []
	for e in _pool:
		if not values.has(e.value):
			values.append(e.value)
	values.sort()
	for v in values:
		var b := UiKit.button(str(v), 34 if values.size() <= 10 else 28, 96 if values.size() <= 10 else 72)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(_answer_hear.bind(v, b))
		pad.add_child(b)
	_area.add_child(pad)
	Tts.speak(_entry.speak)


func _answer_hear(v: int, b: Button) -> void:
	if _locked:
		return
	var ok: bool = v == _entry.value
	var bg := ChoiceGrid.GOOD if ok else ChoiceGrid.BAD
	b.add_theme_stylebox_override("normal", UiKit.box(bg, 14, bg.lightened(0.15)))
	b.add_theme_stylebox_override("hover", UiKit.box(bg, 14, bg.lightened(0.15)))
	_resolve(ok)


func _ask_read() -> void:
	var sys_label := "natif" if _entry.group == "native" else "sino-coréen"
	_area.add_child(DrillKit.prompt_card(str(_entry.value), sys_label, _entry.verified, "En coréen…"))
	# Distracteurs du même système uniquement.
	var same := []
	for e in _pool:
		if e.group == _entry.group:
			same.append(e)
	var q := QuizFactory.make_question(_entry, same, QuizFactory.FR2KO, _rng)
	var grid := ChoiceGrid.new()
	grid.set_choices(q.choices, true)
	grid.chosen.connect(func(i):
		if _locked:
			return
		grid.reveal(q.answer, i)
		_resolve(i == q.answer))
	_area.add_child(grid)


func _resolve(ok: bool) -> void:
	_locked = true
	if ok:
		_score += 1
	else:
		_errors.append(_entry)
		_area.add_child(DrillKit.centered("%d = %s  %s" % [_entry.value, _entry.ko, _entry.roman], 28, UiKit.ACCENT.lightened(0.3), true))
		if _dir == "read":
			Tts.speak(_entry.speak)
	_refresh_header()
	get_tree().create_timer(PAUSE_OK if ok else PAUSE_BAD).timeout.connect(_ask)


# --- Fin ------------------------------------------------------------------

func _finish() -> void:
	if not _running:
		return
	_running = false
	var finished := _left <= 0.0
	UiKit.clear(_host)
	var c := UiKit.vbox(14)
	_host.add_child(UiKit.scroller(c))
	c.add_child(UiKit.label("Temps écoulé !" if finished else "Partie arrêtée", 30, UiKit.TEXT, true))
	c.add_child(UiKit.label("%d bonne(s) réponse(s), %d erreur(s)" % [_score, _errors.size()], 24))
	if finished:
		var record := ProgressStore.submit_score(_record_key(), _score)
		c.add_child(UiKit.label("Nouveau record !" if record else "Record : %d" % ProgressStore.best(_record_key()), 24, UiKit.GOLD, true))
	else:
		c.add_child(UiKit.label("Partie interrompue : le score ne compte pas pour le record.", 18, UiKit.MUTED, false, true))
	if not _errors.is_empty():
		c.add_child(UiKit.label("Erreurs", 20, UiKit.MUTED))
		var seen := {}
		for e in _errors:
			if seen.has(e.srs_base):
				continue
			seen[e.srs_base] = true
			var h := UiKit.hbox(16)
			h.add_child(UiKit.label(str(e.value), 26, UiKit.TEXT, true))
			h.add_child(UiKit.label("%s  %s" % [e.ko, e.roman], 24))
			h.add_child(UiKit.spacer())
			h.add_child(DrillKit.listen_button(e.speak))
			c.add_child(h)
	var again := UiKit.button("Rejouer", 24, 80)
	again.pressed.connect(_begin)
	c.add_child(again)
	var back := UiKit.button("Changer de réglage", 20)
	back.pressed.connect(_show_setup)
	c.add_child(back)

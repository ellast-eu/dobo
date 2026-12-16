extends Screen
## Mode écoute : on entend le mot (sans le voir écrit) et on choisit le sens
## parmi 4 réponses. Après la réponse : hangeul, romanisation, détail à droite.
## Un mot raté revient 3 questions plus loin, jusqu'à être trouvé (RetryQueue).

const CONTENTS := [
	["vocab", "Vocabulaire (mon grade)"],
	["native", "Chiffres natifs"],
	["sino", "Chiffres sino"],
	["both", "Natifs + sino"],
]
const LENGTHS := [[6, "6"], [10, "10"], [15, "15"], [20, "20"]]

var _content := "vocab"
var _length := 10

var _rng := RandomNumberGenerator.new()
var _pool: Array = []
var _queue: RetryQueue
var _total := 0
var _answered := false
var _q: Dictionary

var _host: VBoxContainer
var _grid: ChoiceGrid
var _footer: HBoxContainer


func _ready() -> void:
	_rng.randomize()
	_host = UiKit.vbox(14)
	_host.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_host)
	_show_setup()


# --- Réglage --------------------------------------------------------------

func _show_setup() -> void:
	UiKit.clear(_host)
	app.detail.show_placeholder()
	var c := DrillKit.setup_form(_host)
	c.add_child(UiKit.label("Tu entends un mot sans le voir écrit : choisis la bonne réponse parmi 4. Un mot raté revient un peu plus loin.", 17, UiKit.MUTED, false, true))
	c.add_child(DrillKit.option_row("Contenu", DrillKit.chip_row(CONTENTS, _content, func(v):
		_content = v
		_show_setup())))
	c.add_child(DrillKit.option_row("Longueur", DrillKit.chip_row(LENGTHS, _length, func(v): _length = v)))
	if not Tts.available():
		c.add_child(UiKit.banner("Aucune prononciation disponible : ce mode a besoin du son."))
	var start := UiKit.button("Commencer", 24, 76)
	start.pressed.connect(_begin)
	_host.add_child(start)


func _begin() -> void:
	match _content:
		"native":
			_pool = QuizFactory.number_pool(["native"])
		"sino":
			_pool = QuizFactory.number_pool(["sino"])
		"both":
			_pool = QuizFactory.number_pool(["native", "sino"])
		_:
			_pool = QuizFactory.vocab_pool(ContentDB.current_grade_id())
	var picked := _pool.duplicate()
	picked.shuffle()
	picked = picked.slice(0, mini(_length, picked.size()))
	_total = picked.size()
	_queue = RetryQueue.new(picked)
	_next()


# --- Questions -------------------------------------------------------------

func _next() -> void:
	if _queue.is_done():
		_show_summary()
		return
	_show_question()


func _show_question() -> void:
	UiKit.clear(_host)
	app.detail.show_placeholder("Écoute, puis choisis la réponse.")
	_answered = false
	var e: Dictionary = _queue.current()
	_q = QuizFactory.make_question(e, _pool, QuizFactory.AUDIO2FR, _rng)

	var bar := DrillKit.top_bar(_show_summary)
	# Progression = mots déjà posés une première fois.
	var done: int = _queue.first_try.size()
	var again: bool = _queue.first_try.has(e.srs_base)
	bar.progress.max_value = maxi(_total, 1)
	bar.progress.value = done
	bar.label.text = "à revoir" if again else "%d / %d" % [done + 1, _total]
	_host.add_child(bar.bar)

	_host.add_child(DrillKit.prompt_card("Qu'entends-tu ?", "Mot raté plus tôt : nouvel essai" if again else "Touche ▶ pour réentendre", e.verified))

	_grid = ChoiceGrid.new()
	_grid.set_choices(_q.choices, false)
	_grid.chosen.connect(_on_chosen)
	_host.add_child(_grid)

	_footer = UiKit.hbox(12)
	_footer.add_child(DrillKit.listen_button(e.speak, "▶  Réécouter"))
	_host.add_child(_footer)
	Tts.speak(e.speak)


func _on_chosen(picked: int) -> void:
	if _answered:
		return
	_answered = true
	var e: Dictionary = _q.entry
	var ok: bool = picked == _q.answer
	_grid.reveal(_q.answer, picked)
	_queue.answered(e.srs_base, ok)
	app.show_detail(e.item)

	UiKit.clear(_footer)
	_footer.add_child(DrillKit.listen_button(e.speak, "▶  Réécouter"))
	var v := UiKit.label("%s  %s" % [e.ko, e.roman], 26, UiKit.OK if ok else UiKit.ACCENT.lightened(0.3), true)
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	_footer.add_child(v)
	var nxt := UiKit.button("Suivant", 22, 72)
	nxt.custom_minimum_size.x = 170
	nxt.pressed.connect(_next)
	_footer.add_child(nxt)
	if not ok:
		Tts.speak(e.speak)  # réentendre le bon mot après une erreur


# --- Bilan -----------------------------------------------------------------

func _show_summary() -> void:
	UiKit.clear(_host)
	app.detail.show_placeholder()
	var c := UiKit.vbox(14)
	_host.add_child(UiKit.scroller(c))
	var finished := _queue != null and _queue.is_done()
	c.add_child(UiKit.title_block("Séance terminée" if finished else "Séance interrompue", "듣기"))
	if _queue:
		var seen := _queue.first_try.size()
		c.add_child(UiKit.label("Trouvés du premier coup : %d / %d" % [_queue.first_try_score(), seen], 26, UiKit.TEXT, true))
		var missed := []
		for e in _pool:
			if _queue.first_try.get(e.srs_base, true) == false:
				missed.append(e)
		if not missed.is_empty():
			c.add_child(UiKit.label("Mots à retravailler", 20, UiKit.MUTED))
			for e in missed:
				var h := UiKit.hbox(16)
				var ko := UiKit.label(e.ko, 26, UiKit.TEXT, true)
				ko.custom_minimum_size.x = 140
				h.add_child(ko)
				var fr := UiKit.label("%s — %s" % [e.roman, e.fr], 20)
				fr.size_flags_horizontal = SIZE_EXPAND_FILL
				fr.clip_text = true
				fr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				h.add_child(fr)
				h.add_child(DrillKit.listen_button(e.speak))
				c.add_child(h)
	var again := UiKit.button("Nouvelle séance", 22, 76)
	again.pressed.connect(_show_setup)
	c.add_child(again)

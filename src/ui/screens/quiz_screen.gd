extends Screen
## Quiz à choix multiples : coréen → sens, sens → coréen, écoute → sens,
## et « quelle posture ? » (mannequin 3D à droite).
## Les réponses alimentent la répétition espacée (seulement pour les fiches
## dues ou nouvelles, voir QuizFactory.should_record).

const LENGTH := 10
const CONTENTS := [
	["vocab", "Vocabulaire"],
	["postures", "Postures 3D"],
	["coupes", "Coupes 3D"],
	["manuels", "Manuels 1790"],
	["native", "Chiffres natifs"],
	["sino", "Chiffres sino"],
	["both", "Natifs + sino"],
]

var _content := "vocab"
var _mode := QuizFactory.KO2FR
var _scope_mine := true

var _rng := RandomNumberGenerator.new()
var _pool: Array = []
var _questions: Array = []
var _i := 0
var _score := 0
var _errors: Array = []
var _today := 0
var _answered := false

var _host: VBoxContainer
var _bar: Dictionary
var _grid: ChoiceGrid
var _footer: HBoxContainer


func _ready() -> void:
	_rng.randomize()
	_host = UiKit.vbox(14)
	_host.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_host)
	_show_setup()


# --- Réglage du quiz ------------------------------------------------------

func _show_setup() -> void:
	UiKit.clear(_host)
	var c := DrillKit.setup_form(_host)
	c.add_child(DrillKit.option_row("Contenu", DrillKit.chip_row(CONTENTS, _content, func(v):
		_content = v
		_show_setup())))
	var is_pose := _content == "postures" or _content == "coupes"
	app.set_3d(is_pose)
	if is_pose:
		app.pose_view.set_ghost_pose(null)
		app.pose_view.show_pose(null, false)
		if _content == "postures":
			_mode = QuizFactory.POSE2NAME
			c.add_child(UiKit.label("Le mannequin prend une posture : retrouve son nom.", 17, UiKit.MUTED, false, true))
		else:
			_mode = QuizFactory.CUT2NAME
			c.add_child(UiKit.label("Le mannequin exécute une coupe en boucle : retrouve son nom.", 17, UiKit.MUTED, false, true))
	elif _content == "manuels":
		if not _mode in [QuizFactory.GRAV2NAME, QuizFactory.KO2FR]:
			_mode = QuizFactory.GRAV2NAME
		c.add_child(DrillKit.option_row("Question", DrillKit.chip_row([
			[QuizFactory.GRAV2NAME, "Gravure → nom"], [QuizFactory.KO2FR, "Hanja → sens"]], _mode, func(v):
				_mode = v
				_show_setup())))
		c.add_child(UiKit.label("Les 15 postures du sabre à deux mains (雙手刀), Muyedobotongji, 1790.", 17, UiKit.MUTED, false, true))
	else:
		if _mode in [QuizFactory.POSE2NAME, QuizFactory.CUT2NAME, QuizFactory.GRAV2NAME]:
			_mode = QuizFactory.KO2FR
		var modes := []
		for m in [QuizFactory.KO2FR, QuizFactory.FR2KO, QuizFactory.AUDIO2FR]:
			modes.append([m, QuizFactory.MODE_LABELS[m]])
		c.add_child(DrillKit.option_row("Question", DrillKit.chip_row(modes, _mode, func(v):
			_mode = v
			_show_setup())))
	if _content == "vocab":
		c.add_child(DrillKit.option_row("Portée", DrillKit.chip_row([[true, "Mon grade (%s)" % DrillKit.grade_short()], [false, "Tout"]], _scope_mine, func(v):
			_scope_mine = v
			_show_setup())))
	_pool = _make_pool()
	c.add_child(UiKit.label("%d questions tirées parmi %d éléments, priorité aux fiches à revoir aujourd'hui." % [mini(LENGTH, _pool.size()), _pool.size()], 17, UiKit.GOLD, false, true))
	var start := UiKit.button("Commencer", 24, 76)
	start.disabled = _pool.size() < QuizFactory.N_CHOICES
	start.pressed.connect(func(): _begin(QuizFactory.build_quiz(_pool, _mode, LENGTH, _rng, SM2.today())))
	_host.add_child(start)


func _make_pool() -> Array:
	match _content:
		"native":
			return QuizFactory.number_pool(["native"])
		"sino":
			return QuizFactory.number_pool(["sino"])
		"both":
			return QuizFactory.number_pool(["native", "sino"])
		"postures":
			return QuizFactory.posture_pool()
		"coupes":
			return QuizFactory.cut_pool()
		"manuels":
			return QuizFactory.manual_pool(_mode)
	return QuizFactory.vocab_pool(ContentDB.current_grade_id() if _scope_mine else "")


func _begin(questions: Array) -> void:
	_questions = questions
	_i = 0
	_score = 0
	_errors.clear()
	_today = SM2.today()
	_show_question()


# --- Question -------------------------------------------------------------

func _show_question() -> void:
	if _i >= _questions.size():
		_show_summary()
		return
	_answered = false
	var q: Dictionary = _questions[_i]
	UiKit.clear(_host)
	var ph := "Touche un élément pour l'afficher ici."
	if q.mode == QuizFactory.POSE2NAME:
		ph = "Quelle est cette posture ? Réponds à gauche."
	elif q.mode == QuizFactory.CUT2NAME:
		ph = "Quelle est cette coupe ? Réponds à gauche."
	if q.mode == QuizFactory.GRAV2NAME:
		app.detail.show_item({"image": q.entry.gravure, "image_caption": "Gravure de 1790 : quelle est cette posture ?"})
	else:
		app.detail.show_placeholder(ph)

	_bar = DrillKit.top_bar(_show_summary)
	_bar.progress.max_value = _questions.size()
	_bar.progress.value = _i
	_bar.label.text = "%d / %d · score %d" % [_i + 1, _questions.size(), _score]
	_host.add_child(_bar.bar)

	var hint: String = {
		QuizFactory.KO2FR: "Que signifie…",
		QuizFactory.FR2KO: "Comment dit-on en coréen…",
		QuizFactory.AUDIO2FR: "Qu'entends-tu ?",
		QuizFactory.POSE2NAME: "Regarde le mannequin",
		QuizFactory.CUT2NAME: "Regarde le mouvement",
		QuizFactory.GRAV2NAME: "Regarde la gravure",
	}[q.mode]
	var sub: String = q.prompt_sub if (q.mode != QuizFactory.KO2FR or Settings.get_value("show_roman")) else ""
	_host.add_child(DrillKit.prompt_card(q.prompt, sub, q.entry.verified, hint))

	_grid = ChoiceGrid.new()
	_grid.set_choices(q.choices, q.mode == QuizFactory.FR2KO)
	_grid.chosen.connect(_on_chosen)
	_host.add_child(_grid)

	_footer = UiKit.hbox(12)
	# En « sens → coréen », écouter révélerait la réponse : bouton après coup.
	if q.mode != QuizFactory.FR2KO:
		_footer.add_child(DrillKit.listen_button(q.speak))
	_host.add_child(_footer)
	if q.mode == QuizFactory.AUDIO2FR:
		Tts.speak(q.speak)
	if q.mode == QuizFactory.POSE2NAME:
		_footer.get_child(0).queue_free()  # rien à écouter avant la réponse
		app.pose_view.show_pose(q.entry.pose, true)
	elif q.mode == QuizFactory.CUT2NAME:
		_footer.get_child(0).queue_free()
		app.pose_view.play_sequence(q.entry.steps, true)
	elif q.mode == QuizFactory.GRAV2NAME:
		_footer.get_child(0).queue_free()


func _on_chosen(picked: int) -> void:
	if _answered:
		return
	_answered = true
	var q: Dictionary = _questions[_i]
	var ok: bool = picked == q.answer
	_grid.reveal(q.answer, picked)
	if ok:
		_score += 1
	else:
		_errors.append(q.entry)
	if QuizFactory.should_record(q.srs_key, _today):
		ProgressStore.record(q.srs_key, 4 if ok else 1, _today)
	Tts.speak(q.entry.speak)
	app.show_detail(q.entry.item)

	UiKit.clear(_footer)
	_footer.add_child(DrillKit.listen_button(q.entry.speak, "▶  Réécouter"))
	var verdict := UiKit.label("Bien vu !" if ok else "Réponse : " + str(q.choices[q.answer]), 22, UiKit.OK if ok else UiKit.ACCENT.lightened(0.3), true, true)
	verdict.size_flags_vertical = SIZE_SHRINK_CENTER
	_footer.add_child(verdict)
	var nxt := UiKit.button("Suivant", 22, 72)
	nxt.custom_minimum_size.x = 170
	nxt.pressed.connect(func():
		_i += 1
		_show_question())
	_footer.add_child(nxt)
	_bar.label.text = "%d / %d · score %d" % [_i + 1, _questions.size(), _score]


# --- Bilan ----------------------------------------------------------------

func _show_summary() -> void:
	UiKit.clear(_host)
	app.detail.show_placeholder()
	app.pose_view.stop_sequence()
	var c := UiKit.vbox(14)
	_host.add_child(UiKit.scroller(c))
	var asked := mini(_i + (1 if _answered else 0), _questions.size())
	c.add_child(UiKit.label("Score : %d / %d" % [_score, asked], 32, UiKit.TEXT, true))
	if _errors.is_empty():
		c.add_child(UiKit.label("Aucune erreur." if asked > 0 else "Quiz interrompu.", 22, UiKit.OK if asked > 0 else UiKit.MUTED))
	else:
		c.add_child(UiKit.label("À retravailler", 22, UiKit.MUTED))
		for e in _errors:
			var b := UiKit.row_button(_error_row(e), 72)
			b.pressed.connect(func(): app.show_detail(e.item))
			c.add_child(b)
		var redo := UiKit.button("Refaire les erreurs", 22, 76)
		redo.pressed.connect(func():
			var qs := []
			for e in _errors:
				qs.append(QuizFactory.make_question(e, _pool, _mode, _rng))
			_begin(qs))
		c.add_child(redo)
	var again := UiKit.button("Nouveau quiz", 22, 76)
	again.pressed.connect(_show_setup)
	c.add_child(again)


func _error_row(e: Dictionary) -> HBoxContainer:
	var h := UiKit.hbox(16)
	var ko := UiKit.label(e.ko, 26, UiKit.TEXT, true)
	ko.custom_minimum_size.x = 150
	ko.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(ko)
	var fr := UiKit.label("%s — %s" % [e.roman, e.fr], 20)
	fr.size_flags_vertical = SIZE_SHRINK_CENTER
	fr.clip_text = true
	fr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fr.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(fr)
	return h

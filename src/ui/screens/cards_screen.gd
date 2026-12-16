extends Screen
## Fiches avec répétition espacée SM-2.
## Trois états : choix du paquet -> séance -> bilan.
## Une fiche notée « Raté » ou « Difficile » revient en fin de séance jusqu'à
## être réussie (règle SM-2) ; seule la première note compte pour la planification.

const GRADES := [
	{"q": 1, "label": "Raté"},
	{"q": 3, "label": "Difficile"},
	{"q": 4, "label": "Bien"},
	{"q": 5, "label": "Facile"},
]

var _deck := Decks.VOCAB
var _direction := Decks.KO2FR
var _scope_mine := true

var _queue: Array = []
var _done := 0
var _total := 0
var _graded := {}  # clé -> première note de la séance
var _card: Dictionary
var _today := 0

var _host: VBoxContainer


func _ready() -> void:
	_host = UiKit.vbox(16)
	_host.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_host)
	_show_setup()


# --- Choix du paquet ------------------------------------------------------

func _show_setup() -> void:
	UiKit.clear(_host)
	var content := DrillKit.setup_form(_host)
	var decks := []
	for d in [Decks.VOCAB, Decks.NATIVE, Decks.SINO]:
		decks.append([d, Decks.DECK_LABELS[d]])
	content.add_child(DrillKit.option_row("Paquet", DrillKit.chip_row(decks, _deck, func(v):
		_deck = v
		_show_setup())))
	var dirs := []
	for dir in [Decks.KO2FR, Decks.FR2KO]:
		dirs.append([dir, Decks.direction_label(_deck, dir)])
	content.add_child(DrillKit.option_row("Sens", DrillKit.chip_row(dirs, _direction, func(v):
		_direction = v
		_show_setup())))
	if _deck == Decks.VOCAB:
		content.add_child(DrillKit.option_row("Portée", DrillKit.chip_row([[true, "Mon grade (%s)" % DrillKit.grade_short()], [false, "Tout"]], _scope_mine, func(v):
			_scope_mine = v
			_show_setup())))

	_today = SM2.today()
	var cards := _build()
	var st := Decks.stats(cards, _today)
	var limit := int(Settings.get_value("new_cards_per_session"))
	var n: int = st.due + mini(st.new, limit)
	content.add_child(UiKit.label("%d fiche(s) à revoir · %d nouvelle(s) disponible(s) (max %d par séance)" % [st.due, st.new, limit], 17, UiKit.GOLD, false, true))

	# Boutons fixes sous la zone défilante : toujours visibles.
	var foot := UiKit.hbox(12)
	var start := UiKit.button("Commencer (%d)" % n if n > 0 else "Rien à réviser aujourd'hui", 24, 76)
	start.size_flags_horizontal = SIZE_EXPAND_FILL
	start.disabled = n == 0
	start.pressed.connect(_start)
	foot.add_child(start)
	if n == 0 and st.total > 0:
		var again := UiKit.button("Entraînement libre", 20, 76)
		again.size_flags_horizontal = SIZE_EXPAND_FILL
		again.pressed.connect(_start_free)
		foot.add_child(again)
	_host.add_child(foot)


func _build() -> Array:
	var scope := ContentDB.current_grade_id() if (_deck == Decks.VOCAB and _scope_mine) else ""
	return Decks.build(_deck, _direction, scope, bool(Settings.get_value("show_roman")))


func _start() -> void:
	_begin(Decks.session(_build(), _today, int(Settings.get_value("new_cards_per_session"))), false)


## Révise tout le paquet sans modifier la planification SRS.
func _start_free() -> void:
	var cards := _build()
	cards.shuffle()
	_begin(cards, true)


var _free := false


func _begin(cards: Array, free: bool) -> void:
	_free = free
	_queue = cards
	_total = cards.size()
	_done = 0
	_graded.clear()
	_next()


# --- Séance ---------------------------------------------------------------

func _next() -> void:
	if _queue.is_empty():
		_show_summary()
		return
	_card = _queue.pop_front()
	_show_card(false)


func _show_card(revealed: bool) -> void:
	UiKit.clear(_host)

	var top := UiKit.hbox(12)
	var quit := UiKit.button("Arrêter", 18, 56)
	quit.custom_minimum_size.x = 120
	quit.pressed.connect(_show_summary)
	top.add_child(quit)
	var bar := ProgressBar.new()
	bar.max_value = maxi(_total, 1)
	bar.value = _done
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.custom_minimum_size.y = 12
	top.add_child(bar)
	top.add_child(UiKit.label("%d / %d" % [_done, _total], 20, UiKit.MUTED))
	if _card.speak != "":
		var listen := UiKit.button("▶  Écouter", 18, 56)
		listen.custom_minimum_size.x = 150
		listen.pressed.connect(func(): Tts.speak(_card.speak))
		top.add_child(listen)
	_host.add_child(top)

	# La carte elle-même : un grand bouton qu'on touche pour la retourner.
	var face := UiKit.vbox(12)
	face.alignment = BoxContainer.ALIGNMENT_CENTER
	face.add_child(_centered(_card.front, 76 if _card.front.length() <= 6 else 40, UiKit.TEXT, true))
	if _card.front_sub != "":
		face.add_child(_centered(_card.front_sub, 26, UiKit.GOLD))
	if revealed:
		var sep := HSeparator.new()
		sep.add_theme_constant_override("separation", 24)
		face.add_child(sep)
		face.add_child(_centered(_card.back, 56 if _card.back.length() <= 8 else 32, UiKit.TEXT, true))
		if _card.back_sub != "":
			face.add_child(_centered(_card.back_sub, 26, UiKit.GOLD))
	else:
		face.add_child(_centered("Touche la carte pour la retourner", 18, UiKit.MUTED))
	if not _card.verified:
		var c := CenterContainer.new()
		c.add_child(UiKit.badge_unverified())
		face.add_child(c)
	var card_btn := UiKit.row_button(face, 0)
	card_btn.size_flags_vertical = SIZE_EXPAND_FILL
	card_btn.add_theme_stylebox_override("normal", UiKit.box(UiKit.PANEL_2, 22, UiKit.LINE, 24))
	card_btn.add_theme_stylebox_override("hover", UiKit.box(UiKit.PANEL_2, 22, UiKit.LINE, 24))
	card_btn.add_theme_stylebox_override("pressed", UiKit.box(UiKit.PANEL_2.lightened(0.05), 22, UiKit.GOLD, 24))
	if not revealed:
		card_btn.pressed.connect(_reveal)
	_host.add_child(card_btn)

	var actions := UiKit.hbox(10)
	if revealed:
		for g in GRADES:
			actions.add_child(_grade_button(g))
	else:
		var flip := UiKit.button("Retourner", 24, 80)
		flip.size_flags_horizontal = SIZE_EXPAND_FILL
		flip.pressed.connect(_reveal)
		actions.add_child(flip)
	_host.add_child(actions)


func _reveal() -> void:
	_show_card(true)
	app.show_detail(_card.item)


func _grade_button(g: Dictionary) -> Button:
	var b := UiKit.button("", 20, 80)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	var already := _graded.has(_card.key)
	if _free or already:
		b.text = g.label
	else:
		var preview := SM2.review(ProgressStore.card(_card.key), g.q, _today)
		b.text = "%s\n%s" % [g.label, _interval_text(preview.interval)]
	if g.q < 3:
		b.add_theme_color_override("font_color", UiKit.ACCENT.lightened(0.3))
	b.pressed.connect(_on_graded.bind(g.q))
	return b


func _on_graded(q: int) -> void:
	if not _graded.has(_card.key):
		_graded[_card.key] = q
		if not _free:
			ProgressStore.record(_card.key, q, _today)
	if q < 4:
		_queue.append(_card)  # à revoir dans cette séance
	else:
		_done += 1
	app.detail.show_placeholder()
	_next()


# --- Bilan ----------------------------------------------------------------

func _show_summary() -> void:
	UiKit.clear(_host)
	app.detail.show_placeholder()
	var v := UiKit.vbox(16)
	_host.add_child(v)
	v.add_child(UiKit.label("Séance terminée" if _queue.is_empty() else "Séance interrompue", 30, UiKit.TEXT, true))
	var counts := {}
	for k in _graded:
		counts[_graded[k]] = counts.get(_graded[k], 0) + 1
	for g in GRADES:
		v.add_child(UiKit.label("%s : %d" % [g.label, counts.get(g.q, 0)], 22))
	if _free:
		v.add_child(UiKit.label("Entraînement libre : planification inchangée.", 18, UiKit.MUTED))
	var back := UiKit.button("Retour aux paquets", 22, 76)
	back.pressed.connect(_show_setup)
	v.add_child(back)


func _interval_text(days: int) -> String:
	if days <= 1:
		return "demain"
	if days < 30:
		return "%d j" % days
	return "%d mois" % roundi(days / 30.0)


func _centered(text: String, size: int, color: Color, bold := false) -> Label:
	var l := UiKit.label(text, size, color, bold, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

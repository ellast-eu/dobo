extends Screen
## Accueil : grade actuel, fiches à réviser aujourd'hui, avertissement sur le contenu.


func _init() -> void:
	super()
	uses_detail = false


var _cols: BoxContainer


func _ready() -> void:
	# Paysage : deux colonnes (présentation | fiches du jour), sans défilement.
	# Portrait : empilées.
	_cols = BoxContainer.new()
	_cols.add_theme_constant_override("separation", 28)
	var left := UiKit.vbox(14)
	var right := UiKit.vbox(12)
	for col in [left, right]:
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		_cols.add_child(col)
	add_child(UiKit.scroller(_cols))
	resized.connect(_layout)

	# Page de garde : nom de l'appli au pinceau, sceau, sous-titre.
	var hero := UiKit.hbox(18)
	hero.add_child(UiKit.brush_label("무예도보", 72, UiKit.TEXT))
	var seal := UiKit.seal("圖譜", 58)
	seal.size_flags_vertical = SIZE_SHRINK_CENTER
	hero.add_child(seal)
	left.add_child(hero)
	var sub := Label.new()
	sub.text = "Dobo · carnet de révision de sabre coréen"
	sub.add_theme_font_override("font", UiKit.serif_font())
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", UiKit.GOLD)
	left.add_child(sub)
	left.add_child(UiKit.stroke_rect(320, 14))

	var g := ContentDB.grade(ContentDB.current_grade_id())
	var nxt := ContentDB.next_grade(g.get("id", ""))
	var gp := UiKit.panel(UiKit.PANEL_2, UiKit.RADIUS, 16)
	var gh := UiKit.hbox(16)
	gh.add_child(UiKit.swatch(Color(g.get("couleur_hex", "#888888")), 64, 22))
	var gv := UiKit.vbox(2)
	gv.add_child(UiKit.label("Grade actuel : " + str(g.get("fr", "?")), 22, UiKit.TEXT, true))
	if not nxt.is_empty():
		gv.add_child(UiKit.label("Prochain objectif : " + str(nxt.fr).to_lower(), 18, UiKit.MUTED))
	gh.add_child(gv)
	gp.add_child(gh)
	left.add_child(gp)

	left.add_child(UiKit.note_box(UiKit.DISCLAIMER_AFFILIATION))

	right.add_child(UiKit.title_block("Fiches du jour", "오늘", 24))
	var today := SM2.today()
	var scope := ContentDB.current_grade_id()
	var total_due := 0
	for deck in [Decks.VOCAB, Decks.NATIVE, Decks.SINO]:
		var st := Decks.stats(Decks.build(deck, Decks.KO2FR, scope if deck == Decks.VOCAB else "", true), today)
		total_due += st.due
		var row := UiKit.vbox(0)
		row.add_child(UiKit.label(Decks.DECK_LABELS[deck], 21))
		row.add_child(UiKit.label("%d à revoir · %d nouvelles" % [st.due, st.new], 18, UiKit.GOLD if st.due > 0 else UiKit.MUTED))
		right.add_child(row)

	var go := UiKit.button("Réviser maintenant" if total_due > 0 else "Commencer les fiches", 24, 76)
	go.pressed.connect(func():
		app.train_mode = "cards"
		app.show_screen("train"))
	right.add_child(go)
	_layout()


func _layout() -> void:
	if _cols:
		_cols.vertical = size.x < 900

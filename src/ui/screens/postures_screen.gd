extends Screen
## Postures et gardes (se) ou coupes (begi) : liste à gauche, mannequin 3D à droite.
## Postures : transition animée vers la posture touchée ; comparaison « fantôme » ;
## éditeur de pose en mode développeur.
## Coupes : le mouvement est joué avec la trace de la lame ; rejouer, aller à une étape.
## Manuels : formes anciennes du Muyedobotongji (1790), gravures et texte original.

var _list: VBoxContainer
var _ghost_opt: OptionButton
var _edit_btn: Button
var _selected: Dictionary
var _selected_cut: Dictionary
var _host: VBoxContainer
var _kind := "se"  # se | begi | manuels
var _manual_view := "postures"  # postures | sequence | ouvrages
var _form: Dictionary
var _cut_bar: HBoxContainer


func _init() -> void:
	super()
	uses_3d = true


func _ready() -> void:
	_host = UiKit.vbox(12)
	_host.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(_host)
	_show_list()


func _show_list() -> void:
	UiKit.clear(_host)
	# En-tête : bascule postures / coupes (elle sert de titre), mot coréen au pinceau.
	var head := UiKit.hbox(16)
	var kinds := DrillKit.chip_row([["se", "Postures"], ["begi", "Coupes"], ["manuels", "Manuels 1790"]], _kind, func(v):
		_kind = v
		_show_list())
	kinds.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(kinds)
	var deco := UiKit.brush_label({"se": "자세", "begi": "베기", "manuels": "무예"}[_kind], 40, UiKit.ACCENT)
	deco.size_flags_vertical = SIZE_SHRINK_CENTER
	head.add_child(deco)
	_host.add_child(head)
	app.set_3d(_kind != "manuels")
	if _kind == "begi":
		_show_cuts()
		return
	if _kind == "manuels":
		_show_manuals()
		return

	_host.add_child(UiKit.safety_note())

	var ghost_row := UiKit.hbox(10)
	var gl := UiKit.label("Comparer avec", 18, UiKit.MUTED)
	gl.size_flags_vertical = SIZE_SHRINK_CENTER
	ghost_row.add_child(gl)
	_ghost_opt = OptionButton.new()
	_ghost_opt.custom_minimum_size.y = 56
	_ghost_opt.size_flags_horizontal = SIZE_EXPAND_FILL
	_ghost_opt.add_theme_font_size_override("font_size", 20)
	_ghost_opt.fit_to_longest_item = false  # sinon la plus longue entrée élargit tout l'écran
	_ghost_opt.clip_text = true
	_ghost_opt.add_item("— aucun fantôme —")
	_ghost_opt.set_item_metadata(0, "")
	for p in ContentDB.postures:
		if p.pose != null:
			_ghost_opt.add_item("%s · %s" % [p.roman, p.fr])
			_ghost_opt.set_item_metadata(_ghost_opt.item_count - 1, p.id)
	_ghost_opt.item_selected.connect(_on_ghost)
	ghost_row.add_child(_ghost_opt)
	_host.add_child(ghost_row)

	_list = UiKit.vbox(8)
	_host.add_child(UiKit.scroller(_list))
	var current := ContentDB.current_grade_id()
	for p in ContentDB.postures:
		_list.add_child(_row(p, current))

	if bool(Settings.get_value("dev_mode")):
		_edit_btn = UiKit.button("Éditer la pose (mode dev)", 20)
		_edit_btn.pressed.connect(_open_editor)
		_host.add_child(_edit_btn)

	app.pose_view.set_ghost_pose(null)
	if _selected.is_empty():
		select(ContentDB.postures[0] if not ContentDB.postures.is_empty() else {})
	else:
		select(_selected)


func _row(p: Dictionary, current: String) -> Button:
	var h := UiKit.hbox(14)
	var g := ContentDB.grade(p.grade_min)
	h.add_child(UiKit.swatch(Color(g.get("couleur_hex", "#888888")), 10, 36))
	var ko := UiKit.label(p.hangeul, 24, UiKit.TEXT, true)
	ko.custom_minimum_size.x = 130
	ko.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(ko)
	var txt := UiKit.vbox(0)
	txt.size_flags_horizontal = SIZE_EXPAND_FILL
	txt.size_flags_vertical = SIZE_SHRINK_CENTER
	txt.add_child(UiKit.label(p.roman, 18, UiKit.GOLD))
	var fr := UiKit.label(p.fr, 20)
	fr.clip_text = true
	fr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	txt.add_child(fr)
	h.add_child(txt)
	if p.pose == null:
		h.add_child(UiKit.badge_unverified("pas de 3D"))
	elif not p.verified:
		h.add_child(UiKit.badge_unverified())
	if not ContentDB.is_at_or_below(p.grade_min, current):
		var later := UiKit.label(str(g.get("fr", "")).replace("Ceinture ", ""), 15, UiKit.MUTED)
		later.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(later)
	var b := UiKit.row_button(h, 72)
	b.pressed.connect(func(): select(p))
	return b


# --- Manuels de 1790 ---------------------------------------------------------

func _show_manuals() -> void:
	app.pose_view.stop_sequence()
	if _form.is_empty():
		_form = ContentDB.manual_form("ssangsudo")
	if _form.is_empty():
		_host.add_child(UiKit.label("Aucune forme ancienne dans les données.", 18, UiKit.MUTED))
		return
	var views := DrillKit.chip_row([
		["postures", "%d postures" % _form.postures.size()],
		["sequence", "Séquence (%d)" % _form.sequence.size()],
		["ouvrages", "Les manuels"]], _manual_view, func(v):
			_manual_view = v
			_show_list())
	for c in views.get_children():
		c.custom_minimum_size = Vector2(0, 48)
		c.add_theme_font_size_override("font_size", 17)
	_host.add_child(views)
	_list = UiKit.vbox(8)
	_host.add_child(UiKit.scroller(_list))
	match _manual_view:
		"postures":
			_list.add_child(_form_row())
			for p in _form.postures:
				_list.add_child(_manual_posture_row(p))
			app.show_detail(Items.from_manual_form(_form))
		"sequence":
			_list.add_child(_form_row())
			for st in _form.sequence:
				_list.add_child(_manual_step_row(st))
			app.show_detail(Items.from_manual_step(_form, _form.sequence[0]))
		"ouvrages":
			for b in ContentDB.manual_books():
				_list.add_child(_manual_book_row(b))
			app.show_detail(Items.from_manual_book(ContentDB.manual_book(_form.ouvrage)))


## Ligne d'en-tête de la forme : nom, source, schéma d'ensemble dans la fiche.
func _form_row() -> Button:
	var h := UiKit.hbox(14)
	var ko := UiKit.label(_form.hanja, 30, UiKit.GOLD, true)
	ko.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(ko)
	var txt := UiKit.vbox(0)
	txt.size_flags_horizontal = SIZE_EXPAND_FILL
	txt.size_flags_vertical = SIZE_SHRINK_CENTER
	txt.add_child(UiKit.label("%s · %s" % [_form.hangeul, _form.fr], 19))
	txt.add_child(UiKit.label("Muyedobotongji, 1790 · schéma d'ensemble", 15, UiKit.MUTED))
	h.add_child(txt)
	var b := UiKit.row_button(h, 64)
	b.pressed.connect(func(): app.show_detail(Items.from_manual_form(_form)))
	return b


func _manual_posture_row(p: Dictionary) -> Button:
	var h := UiKit.hbox(14)
	var thumb := PanelContainer.new()
	thumb.add_theme_stylebox_override("panel", UiKit.box(UiKit.PAPER, 6, Color.TRANSPARENT, 2))
	var tr := TextureRect.new()
	tr.texture = load(p.gravure)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(52, 64)
	thumb.add_child(tr)
	thumb.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(thumb)
	var hz := UiKit.label(p.hanja, 24, UiKit.TEXT, true)
	hz.custom_minimum_size.x = 150
	hz.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(hz)
	var txt := UiKit.vbox(0)
	txt.size_flags_horizontal = SIZE_EXPAND_FILL
	txt.size_flags_vertical = SIZE_SHRINK_CENTER
	txt.add_child(UiKit.label(p.hangeul, 17, UiKit.GOLD))
	var fr := UiKit.label(p.fr, 18)
	fr.clip_text = true
	fr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	txt.add_child(fr)
	h.add_child(txt)
	var b := UiKit.row_button(h, 80)
	b.pressed.connect(func(): app.show_detail(Items.from_manual_posture(_form, p)))
	return b


func _manual_step_row(st: Dictionary) -> Button:
	var h := UiKit.hbox(14)
	var n := UiKit.label(str(int(st.n)), 22, UiKit.GOLD, true)
	n.custom_minimum_size.x = 36
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(n)
	var fr := UiKit.label(st.fr, 18, UiKit.TEXT, false, true)
	fr.size_flags_horizontal = SIZE_EXPAND_FILL
	fr.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(fr)
	var b := UiKit.row_button(h, 64)
	b.pressed.connect(func(): app.show_detail(Items.from_manual_step(_form, st)))
	return b


func _manual_book_row(bk: Dictionary) -> Button:
	var h := UiKit.hbox(14)
	var y := UiKit.label(bk.annee, 20, UiKit.GOLD, true)
	y.custom_minimum_size.x = 96
	y.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(y)
	var txt := UiKit.vbox(0)
	txt.size_flags_horizontal = SIZE_EXPAND_FILL
	txt.size_flags_vertical = SIZE_SHRINK_CENTER
	txt.add_child(UiKit.label("%s  %s" % [bk.hanja, bk.hangeul], 20))
	txt.add_child(UiKit.label(bk.roman, 16, UiKit.MUTED))
	h.add_child(txt)
	var b := UiKit.row_button(h, 72)
	b.pressed.connect(func(): app.show_detail(Items.from_manual_book(bk)))
	return b


# --- Coupes ------------------------------------------------------------------

func _show_cuts() -> void:
	app.pose_view.set_ghost_pose(null)
	_host.add_child(UiKit.safety_note())
	_cut_bar = UiKit.hbox(10)
	_host.add_child(_cut_bar)
	_list = UiKit.vbox(8)
	_host.add_child(UiKit.scroller(_list))
	var current := ContentDB.current_grade_id()
	var cuts := ContentDB.cuts.duplicate()
	cuts.sort_custom(func(a, b): return ContentDB.grade_order(a.grade_min) < ContentDB.grade_order(b.grade_min))
	for c in cuts:
		_list.add_child(_cut_row(c, current))
	if _selected_cut.is_empty() and not cuts.is_empty():
		_selected_cut = cuts[0]
	if not _selected_cut.is_empty():
		select_cut(_selected_cut)


func _cut_row(c: Dictionary, current: String) -> Button:
	var h := UiKit.hbox(14)
	var g := ContentDB.grade(c.grade_min)
	h.add_child(UiKit.swatch(Color(g.get("couleur_hex", "#888888")), 10, 36))
	var ko := UiKit.label(c.hangeul, 24, UiKit.TEXT, true)
	ko.custom_minimum_size.x = 130
	ko.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(ko)
	var txt := UiKit.vbox(0)
	txt.size_flags_horizontal = SIZE_EXPAND_FILL
	txt.size_flags_vertical = SIZE_SHRINK_CENTER
	txt.add_child(UiKit.label(c.roman, 18, UiKit.GOLD))
	var fr := UiKit.label(c.fr, 20)
	fr.clip_text = true
	fr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	txt.add_child(fr)
	h.add_child(txt)
	if not c.verified:
		h.add_child(UiKit.badge_unverified())
	if not ContentDB.is_at_or_below(c.grade_min, current):
		var later := UiKit.label(str(g.get("fr", "")).replace("Ceinture ", ""), 15, UiKit.MUTED)
		later.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(later)
	var b := UiKit.row_button(h, 72)
	b.pressed.connect(func(): select_cut(c))
	return b


## Montre une coupe : fiche, mouvement joué une fois, boutons rejouer / étapes.
func select_cut(c: Dictionary) -> void:
	_selected_cut = c
	app.show_detail(Items.from_cut(c))
	app.pose_view.play_sequence(c.etapes)
	if not is_instance_valid(_cut_bar):
		return
	UiKit.clear(_cut_bar)
	var replay := UiKit.button("▶  Rejouer", 20, 56)
	replay.custom_minimum_size.x = 150
	replay.pressed.connect(func(): app.pose_view.play_sequence(c.etapes))
	_cut_bar.add_child(replay)
	var steps := UiKit.flow()
	steps.size_flags_horizontal = SIZE_EXPAND_FILL
	for i in c.etapes.size():
		var st: Dictionary = c.etapes[i]
		if bool(st.get("passage", false)):
			continue
		var b := UiKit.small_chip(str(st.nom))
		b.toggle_mode = false
		b.pressed.connect(func(): app.pose_view.show_step(c.etapes, i))
		steps.add_child(b)
	_cut_bar.add_child(steps)


func select(p: Dictionary) -> void:
	# Le bandeau 3D se met à jour via DetailPanel.shown.
	if p.is_empty():
		return
	_selected = p
	app.show_detail(Items.from_posture(p))
	app.pose_view.show_pose(p.pose, true)


func _on_ghost(i: int) -> void:
	var id: String = _ghost_opt.get_item_metadata(i)
	var other := ContentDB.posture(id)
	app.pose_view.set_ghost_pose(other.get("pose") if not other.is_empty() else null)


func _open_editor() -> void:
	if _selected.is_empty():
		return
	UiKit.clear(_host)
	var ed: Control = load("res://src/ui/components/pose_editor.gd").new(app, _selected)
	ed.closed.connect(_show_list)
	_host.add_child(ed)

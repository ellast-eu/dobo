extends Control
## Fenêtre de réglages par-dessus l'application (voile sombre + panneau centré).

var app: App
var _reset_btn: Button
var _reset_armed := false
var _taps := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			queue_free())
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)

	var vp := get_viewport_rect().size
	var p := UiKit.panel(UiKit.PANEL, 20, 24)
	p.custom_minimum_size = Vector2(minf(880, vp.x - 48), minf(760, vp.y - 48))
	center.add_child(p)
	var v := UiKit.vbox(12)
	p.add_child(UiKit.scroller(v))

	var head := UiKit.hbox()
	head.add_child(UiKit.title_block("Réglages", "설정", 28))
	head.add_child(UiKit.spacer())
	var close := UiKit.button("Fermer", 20, 56)
	close.custom_minimum_size.x = 130
	close.pressed.connect(queue_free)
	head.add_child(close)
	v.add_child(head)

	# Grade actuel
	var grade_opt := OptionButton.new()
	grade_opt.custom_minimum_size.y = 56
	grade_opt.add_theme_font_size_override("font_size", 20)
	var current := ContentDB.current_grade_id()
	for g in ContentDB.grades:
		grade_opt.add_item(g.fr)
		grade_opt.set_item_metadata(grade_opt.item_count - 1, g.id)
		if g.id == current:
			grade_opt.select(grade_opt.item_count - 1)
	grade_opt.item_selected.connect(func(i):
		Settings.set_value("current_grade", grade_opt.get_item_metadata(i))
		app.show_screen(app.current_id))
	v.add_child(_row("Mon grade", grade_opt))

	# Voix
	var voice_row := UiKit.hbox(10)
	var vg := ButtonGroup.new()
	for opt in [[false, "Normale"], [true, "Lente"]]:
		var c := UiKit.chip(opt[1], vg)
		c.button_pressed = bool(Settings.get_value("slow_voice")) == opt[0]
		c.pressed.connect(func(): Settings.set_value("slow_voice", opt[0]))
		voice_row.add_child(c)
	voice_row.add_child(UiKit.spacer())
	var test := UiKit.button("▶  Tester", 20, 56)
	test.custom_minimum_size.x = 150
	test.pressed.connect(func(): Tts.speak("안녕하세요"))
	voice_row.add_child(test)
	v.add_child(_row("Voix", voice_row))
	var sys_ok := Tts.system_available()
	var voice_info := ""
	if Tts.clip_count() > 0:
		voice_info = "Voix embarquée : %d prononciations (Supertonic 3, voix %d), générées par synthèse, à confirmer à l'oreille en cours. " % [Tts.clip_count(), int(Tts.manifest.get("voice", 0))]
	voice_info += "Synthèse Android (secours) : " + ("disponible." if sys_ok else "pas de voix coréenne, utile seulement pour du contenu ajouté sans clip.")
	v.add_child(UiKit.label(voice_info, 15, UiKit.MUTED, false, true))

	# Fiches
	var roman := CheckButton.new()
	roman.text = "Afficher la romanisation au recto des fiches"
	roman.add_theme_font_size_override("font_size", 19)
	roman.custom_minimum_size.y = 56
	roman.button_pressed = bool(Settings.get_value("show_roman"))
	roman.toggled.connect(func(on): Settings.set_value("show_roman", on))
	v.add_child(roman)

	v.add_child(_row("Nouvelles fiches", DrillKit.chip_row([[5, "5"], [10, "10"], [20, "20"], [50, "50"]],
		int(Settings.get_value("new_cards_per_session")),
		func(n): Settings.set_value("new_cards_per_session", n))))
	v.add_child(_row("Nombres", DrillKit.chip_row([[10, "1 à 10"], [20, "1 à 20 (à vérifier)"]],
		int(Settings.get_value("numbers_max")),
		func(n): Settings.set_value("numbers_max", n))))
	# Apparence en 3D : une vignette par personnage, pas de libellé.
	var looks := UiKit.flow()
	var looks_group := ButtonGroup.new()
	for id in Mannequin.SKINS:
		var b := UiKit.image_chip(Mannequin.skin_thumbnail(id), looks_group)
		b.name = "look_" + id
		b.button_pressed = id == str(Settings.get_value("combattant"))
		b.pressed.connect(func(): Settings.set_value("combattant", id))
		looks.add_child(b)
	v.add_child(_row("Combattant 3D", looks))

	# Réinitialisation en deux appuis (pas de boîte de dialogue modale).
	_reset_btn = UiKit.button("Réinitialiser ma progression", 20, 56)
	_reset_btn.pressed.connect(_on_reset)
	v.add_child(_reset_btn)

	# Ligne de version : 5 touches activent/désactivent le mode développeur
	# (éditeur de pose), comme le mode caché de Règles vitales.
	var version := Button.new()
	version.flat = true
	version.text = "Version %s (build %s) · code MIT · polices OFL · 100 %% hors-ligne, aucune donnée envoyée." % [
		ProjectSettings.get_setting("application/config/version"),
		ProjectSettings.get_setting("application/config/build", "local")]
	version.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	version.alignment = HORIZONTAL_ALIGNMENT_LEFT
	version.add_theme_font_size_override("font_size", 15)
	version.add_theme_color_override("font_color", UiKit.MUTED)
	version.add_theme_color_override("font_pressed_color", UiKit.MUTED)
	version.add_theme_color_override("font_hover_color", UiKit.MUTED)
	version.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	version.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	version.pressed.connect(_on_version_tap)
	v.add_child(version)

	_add_credits(v)


## Crédits : mention de non-affiliation et sources de tout le contenu.
func _add_credits(v: VBoxContainer) -> void:
	v.add_child(HSeparator.new())
	v.add_child(UiKit.title_block("Crédits et sources", "출처", 24))
	v.add_child(UiKit.note_box(UiKit.DISCLAIMER_AFFILIATION, 15))
	var lines := [
		["Vocabulaire", ContentDB.source_of("vocab.json")],
		["Chiffres", ContentDB.source_of("numbers.json")],
		["Grades", ContentDB.source_of("grades.json")],
		["Postures", ContentDB.source_of("postures.json")],
		["Coupes", ContentDB.source_of("coupes.json")],
		["Manuels de 1790", ContentDB.source_of("manuels.json")],
		["Prononciation", "synthèse vocale hors ligne, modèle Supertonic 3 (Supertone Inc., licence OpenRAIL-M) via sherpa-onnx (Apache 2.0)."],
		["Polices", "Noto Sans KR, Gowun Batang, Nanum Brush Script (SIL Open Font License 1.1)."],
		["Pratiquantes 3D", "modèles créés avec MakeHuman et MPFB 2 ; corps, peaux, cheveux, yeux, cils et sourcils de la MakeHuman Community (CC0) ; dobok modélisé pour l'application."],
		["Moteur", "Godot Engine (licence MIT)."],
		["Code", "© 2026 Stella Caltagirone, licence MIT."],
	]
	for l in lines:
		if str(l[1]) == "":
			continue
		var rt := RichTextLabel.new()
		rt.bbcode_enabled = true
		rt.fit_content = true
		rt.scroll_active = false
		rt.mouse_filter = Control.MOUSE_FILTER_PASS  # laisse défiler la fenêtre
		rt.add_theme_font_size_override("normal_font_size", 15)
		rt.add_theme_font_size_override("bold_font_size", 15)
		rt.add_theme_font_override("bold_font", UiKit.bold_font())
		rt.add_theme_color_override("default_color", UiKit.MUTED)
		rt.text = "[b][color=#%s]%s[/color][/b] · %s" % [UiKit.TEXT.to_html(false), l[0], str(l[1]).replace("[", "[lb]")]
		v.add_child(rt)


## Intitulé à gauche (largeur fixe), réglage à droite : une ligne par réglage.
func _row(title: String, control: Control) -> HBoxContainer:
	var h := UiKit.hbox(14)
	var l := UiKit.label(title, 18, UiKit.MUTED)
	l.custom_minimum_size = Vector2(150, 56)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = SIZE_SHRINK_BEGIN
	h.add_child(l)
	control.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(control)
	return h


func _on_reset() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_btn.text = "Confirmer : tout effacer ?"
		_reset_btn.add_theme_color_override("font_color", UiKit.WARN)
		return
	ProgressStore.reset()
	_reset_armed = false
	_reset_btn.text = "Progression effacée"
	_reset_btn.disabled = true
	app.show_screen(app.current_id)


func _on_version_tap() -> void:
	_taps += 1
	if _taps < 5:
		return
	_taps = 0
	var on := not bool(Settings.get_value("dev_mode"))
	Settings.set_value("dev_mode", on)
	app.toast("Mode développeur %s : éditeur de pose dans l'onglet Postures." % ("activé" if on else "désactivé"))
	if app.current_id == "postures":
		app.show_screen("postures")

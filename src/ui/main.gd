class_name App
extends Control
## Application principale : barre de navigation, panneau gauche (écran courant),
## panneau droit : fiche de détail, ou, pour les écrans 3D, bandeau résumé +
## scène 3D, avec un bouton « Fiche » pour alterner scène et fiche complète.
## Paysage = côte à côte, portrait = empilés.

const SCREENS := [
	{"id": "home", "label": "Accueil", "path": "res://src/ui/screens/home_screen.gd"},
	{"id": "vocab", "label": "Vocabulaire", "short": "Vocab.", "path": "res://src/ui/screens/vocab_screen.gd"},
	{"id": "numbers", "label": "Chiffres", "path": "res://src/ui/screens/numbers_screen.gd"},
	{"id": "postures", "label": "Postures", "path": "res://src/ui/screens/postures_screen.gd"},
	{"id": "grades", "label": "Grades", "path": "res://src/ui/screens/grades_screen.gd"},
	{"id": "train", "label": "Réviser", "path": "res://src/ui/screens/train_screen.gd"},
]

var detail: DetailPanel
## Scène 3D, créée une fois et gardée d'un écran à l'autre.
var pose_view: PoseView
var current_id := ""
## Mode affiché dans l'onglet Réviser (fiches, quiz, écoute, compte).
var train_mode := "cards"

var _title: Control
var _nav_spacer: Control
var _nav_buttons := {}
var _gear: Button
var _body: BoxContainer
var _left: PanelContainer
var _left_host: MarginContainer
var _right: VBoxContainer
var _caption: Button
var _caption_box: HBoxContainer
var _bar: HBoxContainer
var _fiche_btn: Button
var _3d_on := false
var _fiche := false  # true = fiche complète à la place de la scène 3D
var _detail_wanted := true
var _screen: Screen
var _toast: PanelContainer
var _toast_label: Label
var _toast_tween: Tween


func _ready() -> void:
	theme = UiKit.build_theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = UiKit.BG
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	# Papier hanji sombre, répété, à peine visible.
	var paper := TextureRect.new()
	paper.texture = UiKit.hanji_texture()
	paper.stretch_mode = TextureRect.STRETCH_TILE
	paper.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(paper)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)

	var root := UiKit.vbox(14)
	margin.add_child(root)
	root.add_child(_build_nav())

	_body = BoxContainer.new()
	_body.add_theme_constant_override("separation", 16)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	root.add_child(_body)

	_left = UiKit.panel()
	_left.size_flags_horizontal = SIZE_EXPAND_FILL
	_left.size_flags_vertical = SIZE_EXPAND_FILL
	_left_host = MarginContainer.new()
	_left.add_child(_left_host)
	_body.add_child(_left)

	_right = UiKit.vbox(10)
	_right.size_flags_horizontal = SIZE_EXPAND_FILL
	_right.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_child(_right)
	_build_caption()
	_right.add_child(_caption)
	pose_view = PoseView.new()
	pose_view.size_flags_stretch_ratio = 1.0
	_right.add_child(pose_view)
	detail = DetailPanel.new()
	detail.shown.connect(_update_caption)
	_right.add_child(detail)
	_bar = _build_view_bar()
	_right.add_child(_bar)

	_build_toast()
	Tts.unavailable.connect(_on_tts_unavailable)
	resized.connect(_update_orientation)
	_update_orientation()
	show_screen("home")


func show_screen(id: String) -> void:
	for s in SCREENS:
		if s.id != id:
			continue
		if _screen:
			_screen.queue_free()
		detail.show_placeholder()
		pose_view.stop_sequence()  # une coupe en boucle (quiz) ne survit pas à l'écran
		_screen = load(s.path).new()
		_screen.app = self
		set_panels(_screen.uses_detail, _screen.uses_3d)
		current_id = id
		_left_host.add_child(_screen)
		for k in _nav_buttons:
			_nav_buttons[k].set_pressed_no_signal(k == id)
		return


## Panneau droit : fiche de détail et/ou scène 3D.
func set_panels(uses_detail: bool, uses_3d: bool) -> void:
	_detail_wanted = uses_detail
	set_3d(uses_3d)


## Affiche ou masque la scène 3D. En 3D, la fiche est remplacée par un bandeau
## résumé ; le bouton « Fiche » (ou un toucher sur le bandeau) l'ouvre en grand.
func set_3d(on: bool) -> void:
	_3d_on = on
	if not on:
		_fiche = false
	_apply_right()


func show_fiche(on: bool) -> void:
	_fiche = on and _3d_on
	_apply_right()


func _apply_right() -> void:
	_caption.visible = _3d_on and not _fiche
	_bar.visible = _3d_on
	pose_view.visible = _3d_on and not _fiche
	detail.visible = (_3d_on and _fiche) or (not _3d_on and _detail_wanted)
	_fiche_btn.set_pressed_no_signal(_fiche)
	_fiche_btn.text = "3D" if _fiche else "Fiche"
	_right.visible = _3d_on or _detail_wanted


func show_detail(item: Dictionary) -> void:
	detail.show_item(item)


func toast(text: String, seconds := 4.0) -> void:
	_toast_label.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(func(): _toast.visible = false)


func open_settings() -> void:
	var overlay: Control = load("res://src/ui/screens/settings_overlay.gd").new()
	overlay.app = self
	add_child(overlay)


# --- Construction ---------------------------------------------------------

func _build_nav() -> Control:
	var bar := UiKit.hbox(10)
	# Marque : sceau + nom de l'appli au pinceau.
	var brand := UiKit.hbox(10)
	brand.add_child(UiKit.seal("圖譜", 46))
	var name := UiKit.brush_label("무예도보", 46, UiKit.TEXT)
	name.size_flags_vertical = SIZE_SHRINK_CENTER
	brand.add_child(name)
	_title = brand
	_title.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.add_child(_title)
	_nav_spacer = UiKit.spacer()
	bar.add_child(_nav_spacer)
	var group := ButtonGroup.new()
	for s in SCREENS:
		var b := UiKit.chip(s.label, group)
		b.custom_minimum_size = Vector2(120, UiKit.TOUCH_H)
		b.pressed.connect(show_screen.bind(s.id))
		_nav_buttons[s.id] = b
		bar.add_child(b)
	_gear = UiKit.button("Réglages", 20)
	_gear.custom_minimum_size.x = 120
	_gear.pressed.connect(open_settings)
	bar.add_child(_gear)
	return bar


## Bandeau résumé au-dessus de la scène 3D : hangeul, romanisation, sens,
## badge et bouton d'écoute. Le toucher ouvre la fiche complète.
func _build_caption() -> void:
	_caption = Button.new()
	_caption.custom_minimum_size.y = 84
	_caption.size_flags_horizontal = SIZE_EXPAND_FILL
	_caption.add_theme_stylebox_override("normal", UiKit.box(Color(UiKit.PANEL, 0.96), UiKit.RADIUS, UiKit.GOLD.darkened(0.5), 10))
	_caption.add_theme_stylebox_override("hover", UiKit.box(Color(UiKit.PANEL_2, 0.96), UiKit.RADIUS, UiKit.GOLD.darkened(0.3), 10))
	_caption.add_theme_stylebox_override("pressed", UiKit.box(Color(UiKit.PANEL_2, 0.96), UiKit.RADIUS, UiKit.GOLD, 10))
	_caption.pressed.connect(func(): show_fiche(true))
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 14)
	_caption_box = UiKit.hbox(14)
	m.add_child(_caption_box)
	_caption.add_child(m)
	_caption.visible = false


func _update_caption(item: Dictionary) -> void:
	UiKit.clear(_caption_box)
	if item.is_empty() or item.has("_placeholder"):
		var l := UiKit.label(str(item.get("_placeholder", "")), 18, UiKit.MUTED)
		l.size_flags_vertical = SIZE_SHRINK_CENTER
		_caption_box.add_child(l)
		UiKit.ignore_mouse(_caption_box)
		return
	var big := UiKit.label(str(item.get("big", "")), 32, UiKit.TEXT, true)
	big.size_flags_vertical = SIZE_SHRINK_CENTER
	_caption_box.add_child(big)
	var txt := UiKit.vbox(0)
	txt.size_flags_horizontal = SIZE_EXPAND_FILL
	txt.size_flags_vertical = SIZE_SHRINK_CENTER
	if str(item.get("sub", "")) != "":
		var sub := UiKit.label(item.sub, 17, UiKit.GOLD)
		sub.clip_text = true
		sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		txt.add_child(sub)
	if str(item.get("fr", "")) != "":
		var fr := UiKit.label(item.fr, 19, UiKit.TEXT)
		fr.clip_text = true
		fr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		txt.add_child(fr)
	_caption_box.add_child(txt)
	if not item.get("verified", true):
		_caption_box.add_child(UiKit.badge_unverified())
	var more := UiKit.label("Fiche ›", 17, UiKit.GOLD)
	more.size_flags_vertical = SIZE_SHRINK_CENTER
	_caption_box.add_child(more)
	UiKit.ignore_mouse(_caption_box)
	# Le bouton d'écoute reste cliquable dans le bandeau.
	if str(item.get("speak", "")) != "":
		var listen := UiKit.button("▶", 22, 60)
		listen.custom_minimum_size.x = 64
		listen.size_flags_vertical = SIZE_SHRINK_CENTER
		listen.pressed.connect(func(): Tts.speak(item.speak))
		_caption_box.add_child(listen)


## Barre de la scène : 4 vues · vitesse (cycle) · repères · fiche.
func _build_view_bar() -> HBoxContainer:
	var bar := UiKit.hbox(6)
	for v in [["face", "Face"], ["profil", "Profil"], ["dessus", "Dessus"], ["trois_quarts", "3/4"]]:
		var vb := _tool_button(v[1])
		vb.pressed.connect(func():
			show_fiche(false)  # choisir une vue ramène à la scène
			pose_view.set_view(v[0]))
		bar.add_child(vb)
	var speed := _tool_button("")
	var speeds := [1.0, 0.5, 0.25]
	var labels := {1.0: "1×", 0.5: "0,5×", 0.25: "0,25×"}
	var show_speed := func(): speed.text = labels.get(pose_view.speed, "1×")
	show_speed.call()
	speed.pressed.connect(func():
		pose_view.speed = speeds[(speeds.find(pose_view.speed) + 1) % speeds.size()]
		show_speed.call())
	speed.tooltip_text = "Vitesse des transitions"
	bar.add_child(speed)
	var guides := _tool_button("Repères")
	guides.toggle_mode = true
	guides.button_pressed = true
	guides.toggled.connect(pose_view.set_guides)
	bar.add_child(guides)
	_fiche_btn = _tool_button("Fiche")
	_fiche_btn.toggle_mode = true
	_fiche_btn.toggled.connect(show_fiche)
	bar.add_child(_fiche_btn)
	bar.visible = false
	return bar


func _tool_button(text: String) -> Button:
	var b := UiKit.button(text, 17, 52)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 0
	b.clip_text = true  # la barre peut rétrécir sans pousser la mise en page
	b.add_theme_stylebox_override("normal", UiKit.box(UiKit.PANEL_2, 12, UiKit.LINE, 4))
	b.add_theme_stylebox_override("hover", UiKit.box(UiKit.PANEL_2.lightened(0.06), 12, UiKit.LINE, 4))
	b.add_theme_stylebox_override("pressed", UiKit.box(UiKit.ACCENT.darkened(0.25), 12, UiKit.ACCENT, 4))
	b.add_theme_stylebox_override("hover_pressed", UiKit.box(UiKit.ACCENT.darkened(0.2), 12, UiKit.ACCENT, 4))
	return b


func _build_toast() -> void:
	_toast = UiKit.panel(UiKit.PANEL_2, 14, 18)
	_toast.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL_2, 14, UiKit.GOLD.darkened(0.3), 18))
	_toast_label = UiKit.label("", 20, UiKit.TEXT, false, true)
	_toast.add_child(_toast_label)
	_toast.visible = false
	_toast.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toast)


func _update_orientation() -> void:
	var portrait := size.y > size.x
	_body.vertical = portrait
	_left.size_flags_stretch_ratio = 1.25 if portrait else 1.0
	_right.size_flags_stretch_ratio = 1.0 if portrait else 1.1
	_title.visible = not portrait
	_nav_spacer.visible = not portrait
	for s in SCREENS:
		_nav_buttons[s.id].text = s.get("short", s.label) if portrait else s.label
	for b in _nav_buttons.values():
		b.custom_minimum_size.x = 0 if portrait else 120
		b.size_flags_horizontal = SIZE_EXPAND_FILL if portrait else SIZE_FILL
		b.clip_text = portrait
		b.add_theme_font_size_override("font_size", 17 if portrait else 20)
	_gear.clip_text = portrait
	_gear.custom_minimum_size.x = 0 if portrait else 120
	_gear.size_flags_horizontal = SIZE_EXPAND_FILL if portrait else SIZE_FILL
	_gear.add_theme_font_size_override("font_size", 17 if portrait else 20)
	# Message flottant centré en bas.
	var w := minf(size.x - 64, 760)
	_toast.custom_minimum_size.x = w
	_toast.position = Vector2((size.x - w) / 2.0, size.y - 150)


func _on_tts_unavailable(_text: String) -> void:
	toast("Aucune voix coréenne installée. Android : Paramètres › Synthèse vocale › moteur Google › installer « coréen ». En attendant, appuie-toi sur la romanisation.", 7.0)

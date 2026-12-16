class_name DetailPanel
extends PanelContainer
## Panneau de droite : fiche détaillée de l'élément sélectionné.
## Au jalon (c), la scène 3D viendra s'insérer au-dessus de ce panneau.
## Format de l'élément : voir src/ui/items.gd.

## Émis à chaque affichage ({"_placeholder": texte} = vide) : le bandeau de la scène 3D suit.
signal shown(item: Dictionary)

var _content: VBoxContainer


func _init() -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	_content = UiKit.vbox(16)
	add_child(UiKit.scroller(_content))
	show_placeholder()


func show_placeholder(text := "Touche un élément pour l'afficher ici.") -> void:
	UiKit.clear(_content)
	shown.emit({"_placeholder": text})
	var l := UiKit.label(text, 22, UiKit.MUTED, false, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size_flags_vertical = SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_content.add_child(l)


func show_item(item: Dictionary) -> void:
	UiKit.clear(_content)
	shown.emit(item)

	var head := UiKit.hbox(16)
	if item.has("swatch"):
		head.add_child(UiKit.grade_swatch(item.swatch, 64, 32) if item.swatch is Dictionary else UiKit.swatch(item.swatch, 64, 32))
	var big := UiKit.label(str(item.get("big", "")), 72 if str(item.get("big", "")).length() <= 6 else 44, UiKit.TEXT, true, true)
	head.add_child(big)
	_content.add_child(head)

	if item.get("sub", "") != "":
		_content.add_child(UiKit.label(item.sub, 30, UiKit.GOLD, false, true))
	if item.get("fr", "") != "":
		_content.add_child(UiKit.label(item.fr, 28, UiKit.TEXT, false, true))

	var tags := UiKit.flow(8)
	if not item.get("verified", true):
		tags.add_child(UiKit.badge_unverified())
	for f in item.get("flags", []):
		tags.add_child(UiKit.badge_unverified(f))
	if tags.get_child_count() > 0:
		_content.add_child(tags)

	if item.get("speak", "") != "":
		_content.add_child(_listen_button(item.speak))

	if str(item.get("image", "")) != "":
		_content.add_child(_engraving(item.image, 420, str(item.get("image_caption", ""))))
	if not item.get("images", []).is_empty():
		var row := UiKit.flow(12)
		for im in item.images:
			row.add_child(_engraving(im.path, 230, str(im.get("label", ""))))
		_content.add_child(row)

	if str(item.get("lead", "")) != "":
		_content.add_child(UiKit.label(item.lead, 22, UiKit.TEXT, false, true))

	for s in item.get("sections", []):
		_content.add_child(_section(s))

	for n in item.get("notes", []):
		if str(n) != "":
			_content.add_child(UiKit.label(n, 17, UiKit.MUTED, false, true))


func _section(s: Dictionary) -> Control:
	var p := UiKit.panel(UiKit.PANEL_2, 14, 16)
	var v := UiKit.vbox(8)
	p.add_child(v)
	var st := UiKit.label(s.get("title", ""), 19, UiKit.GOLD, false, true)
	st.add_theme_font_override("font", UiKit.title_font())
	v.add_child(st)
	if s.has("big"):
		var h := UiKit.hbox(18)
		h.add_child(UiKit.label(s.big, 48, UiKit.TEXT, true))
		var sub := UiKit.label(s.get("sub", ""), 28, UiKit.GOLD)
		sub.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(sub)
		h.add_child(UiKit.spacer())
		if s.get("speak", "") != "":
			var b := _listen_button(s.speak)
			b.size_flags_vertical = SIZE_SHRINK_CENTER
			h.add_child(b)
		v.add_child(h)
	if str(s.get("text", "")) != "":
		var t := UiKit.label(s.text, 28, UiKit.TEXT, false, true)
		t.add_theme_constant_override("line_spacing", 6)
		v.add_child(t)
	for line in s.get("lines", []):
		v.add_child(UiKit.label("•  " + str(line), 20, UiKit.TEXT, false, true))
	return p


## Gravure sur fond papier (encre seule dans le fichier).
func _engraving(path: String, height: int, caption := "") -> Control:
	var box := UiKit.vbox(6)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(UiKit.PAPER, 10, Color.TRANSPARENT, 10))
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(0, height)
	if tr.texture:
		var ratio := float(tr.texture.get_width()) / tr.texture.get_height()
		tr.custom_minimum_size.x = height * ratio if height < 400 else 0.0
	p.add_child(tr)
	box.add_child(p)
	if caption != "":
		var c := UiKit.label(caption, 15, UiKit.MUTED, false, height >= 400)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if height < 400 else HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(c)
	return box


func _listen_button(text: String) -> Button:
	var b := UiKit.button("▶  Écouter", 22)
	b.custom_minimum_size.x = 180
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.pressed.connect(func(): Tts.speak(text))
	return b

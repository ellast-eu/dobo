class_name UiKit
extends RefCounted
## Thème « dojang » et petits constructeurs de composants, partagés par tous les écrans.
## Encre (먹) et papier hanji pour les fonds, laque sombre pour les panneaux,
## vermillon des temples (단청) pour l'accent, laiton de la garde du sabre pour
## les filets, jade pour les réussites.
## Base 800×800 (échelle ×1,5 sur une tablette 1920×1200, dans les deux orientations),
## cibles tactiles ≥ 64 px.

const BG := Color("#0f0d0b")
const PANEL := Color("#1a1713")
const PANEL_2 := Color("#262119")
const LINE := Color("#3d3428")
const PAPER := Color("#ece0c6")  # fond papier des gravures anciennes
const TEXT := Color("#efe6d2")
const MUTED := Color("#a59b87")
const ACCENT := Color("#b8322a")
const GOLD := Color("#c9a24a")
const WARN := Color("#f0b54a")
const WARN_BG := Color("#3a2a10")
const OK := Color("#5fae92")

const FONT_PATH := "res://assets/fonts/NotoSansKR-subset.ttf"
const TITLE_FONT := "res://assets/fonts/GowunBatang-Bold-subset.ttf"
const SERIF_FONT := "res://assets/fonts/GowunBatang-Regular-subset.ttf"
const BRUSH_FONT := "res://assets/fonts/NanumBrush-subset.ttf"
const TOUCH_H := 64
const RADIUS := 8

static var _regular: FontVariation
static var _bold: FontVariation
static var _stroke: ImageTexture
static var _hanji: ImageTexture


static func build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = regular_font()
	t.default_font_size = 22

	t.set_color("font_color", "Label", TEXT)

	t.set_stylebox("normal", "Button", lacquer(PANEL_2, LINE))
	t.set_stylebox("hover", "Button", lacquer(PANEL_2.lightened(0.05), GOLD.darkened(0.45)))
	t.set_stylebox("pressed", "Button", lacquer(ACCENT.darkened(0.15), GOLD.darkened(0.1)))
	t.set_stylebox("hover_pressed", "Button", lacquer(ACCENT.darkened(0.08), GOLD))
	t.set_stylebox("disabled", "Button", lacquer(PANEL, LINE))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", MUTED.darkened(0.3))

	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(st, "CheckButton", lacquer(PANEL_2, LINE) if st != "focus" else StyleBoxEmpty.new())

	t.set_stylebox("panel", "PanelContainer", box(Color(PANEL, 0.94), RADIUS + 2, LINE, 18))
	t.set_stylebox("panel", "PopupMenu", box(PANEL_2, RADIUS, GOLD.darkened(0.4), 10))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", GOLD)
	t.set_stylebox("hover", "PopupMenu", box(ACCENT.darkened(0.3), 4, Color.TRANSPARENT, 4))
	t.set_constant("v_separation", "PopupMenu", 22)
	t.set_font_size("font_size", "PopupMenu", 24)

	var grab := box(MUTED.darkened(0.3), 6, Color.TRANSPARENT, 0)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", box(Color(0, 0, 0, 0), 6, Color.TRANSPARENT, 4))

	t.set_stylebox("background", "ProgressBar", box(PANEL_2, 6, Color.TRANSPARENT, 0))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 6, Color.TRANSPARENT, 0))
	t.set_color("font_color", "ProgressBar", Color.TRANSPARENT)

	t.set_stylebox("slider", "HSlider", box(PANEL_2, 6, LINE, 6))
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT.darkened(0.1), 6, Color.TRANSPARENT, 6))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, 6, Color.TRANSPARENT, 6))
	t.set_color("separator", "HSeparator", LINE)
	return t


## Bouton laqué : fond sombre, filet de laiton, ombre portée basse (relief discret).
static func lacquer(bg: Color, border: Color) -> StyleBoxFlat:
	var s := box(bg, RADIUS, border, 14)
	s.set_border_width_all(1)
	s.border_width_bottom = 3
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 2
	s.shadow_offset = Vector2(0, 2)
	return s


static func box(bg: Color, radius := 14, border := Color.TRANSPARENT, pad := 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	if border.a > 0.0:
		s.border_color = border
		s.set_border_width_all(2)
	s.anti_aliasing = true
	return s


## Noto Sans KR est une police variable : on fixe la graisse explicitement.
static func _weight(w: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(FONT_PATH)
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return f


static func regular_font() -> FontVariation:
	if _regular == null:
		_regular = _weight(400)
	return _regular


static func bold_font() -> FontVariation:
	if _bold == null:
		_bold = _weight(700)
	return _bold


## Police de titre français (Gowun Batang, à empattements).
static func title_font() -> Font:
	return load(TITLE_FONT)


static func serif_font() -> Font:
	return load(SERIF_FONT)


## Police au pinceau (Nanum Brush Script) : décor, jamais pour le hangeul à apprendre.
static func brush_font() -> Font:
	return load(BRUSH_FONT)


static func brush_label(text: String, size := 44, color := ACCENT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", brush_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## En-tête d'écran : mot coréen au pinceau, titre français à empattements,
## trait de pinceau vermillon dessous.
static func title_block(fr: String, ko := "", size := 32) -> VBoxContainer:
	var v := vbox(0)
	var row := hbox(14)
	if ko != "":
		var k := brush_label(ko, int(size * 1.45), ACCENT.lightened(0.08))
		k.size_flags_vertical = Control.SIZE_SHRINK_END
		row.add_child(k)
	var t := Label.new()
	t.text = fr
	t.add_theme_font_override("font", title_font())
	t.add_theme_font_size_override("font_size", size)
	t.add_theme_color_override("font_color", TEXT)
	t.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(t)
	v.add_child(row)
	v.add_child(stroke_rect(220, 14))
	return v


## Trait de pinceau (texture générée) à placer sous un titre.
static func stroke_rect(w := 220, h := 14, color := ACCENT) -> TextureRect:
	var r := TextureRect.new()
	r.texture = brush_stroke_texture()
	r.custom_minimum_size = Vector2(w, h)
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r.modulate = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Sceau rouge (낙관) : deux caractères empilés (ou quatre en grille 2×2),
## comme au bas d'une calligraphie. 圖譜 (dobo) : « recueil illustré ».
static func seal(chars := "圖譜", size := 58) -> PanelContainer:
	var p := PanelContainer.new()
	var st := box(ACCENT, 5, ACCENT.darkened(0.35), 3)
	st.set_border_width_all(2)
	p.add_theme_stylebox_override("panel", st)
	p.custom_minimum_size = Vector2(size, size)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := GridContainer.new()
	g.columns = 2 if chars.length() == 4 else 1
	g.add_theme_constant_override("h_separation", 0)
	g.add_theme_constant_override("v_separation", -int(size * 0.12))
	for c in chars:
		var l := Label.new()
		l.text = c
		l.add_theme_font_override("font", bold_font())
		l.add_theme_font_size_override("font_size", int(size * 0.36))
		l.add_theme_color_override("font_color", Color("#f6ead6"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(l)
	p.add_child(g)
	return p


## Trait de pinceau sec : départ appuyé, fin effilée et fibres qui se séparent.
static func brush_stroke_image(w := 512, h := 64, seed := 11) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var streak := PackedFloat32Array()
	for y in h:
		streak.append(rng.randf())
	for x in w:
		var u := float(x) / w
		var thick := (0.30 + 0.70 * sin(clampf(u * 1.15, 0.0, 1.0) * PI * 0.5)) * (1.0 - pow(u, 3.0) * 0.85)
		var center := h * (0.5 + 0.06 * sin(u * 5.0))
		var half := h * 0.42 * thick
		for y in h:
			var d := absf(y - center)
			if d > half:
				continue
			var a := clampf((half - d) / 2.5, 0.0, 1.0)
			# Brosse sèche : des fibres disparaissent vers la fin du trait.
			if u > 0.45 and streak[y] < (u - 0.45) * 1.4:
				a *= 0.15
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return img


static func brush_stroke_texture() -> ImageTexture:
	if _stroke == null:
		_stroke = ImageTexture.create_from_image(brush_stroke_image())
	return _stroke


## Papier hanji sombre : grain fin et fibres claires, à répéter en fond.
static func hanji_image(w := 256, seed := 3, base := Color("#15120f")) -> Image:
	var img := Image.create(w, w, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for y in w:
		for x in w:
			img.set_pixel(x, y, base.lightened(rng.randf_range(-0.03, 0.035)))
	for i in 140:
		var px := rng.randf() * w
		var py := rng.randf() * w
		var ang := rng.randf() * TAU
		var length := rng.randi_range(8, 34)
		var bend := rng.randf_range(-0.08, 0.08)
		var lift := rng.randf_range(0.04, 0.10)
		for s in length:
			ang += bend
			px = fposmod(px + cos(ang), w)
			py = fposmod(py + sin(ang), w)
			var c := img.get_pixel(int(px), int(py))
			img.set_pixel(int(px), int(py), c.lightened(lift))
	return img


static func hanji_texture() -> ImageTexture:
	if _hanji == null:
		_hanji = ImageTexture.create_from_image(hanji_image())
	return _hanji


static func label(text: String, size := 22, color := TEXT, bold := false, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", bold_font())
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func button(text: String, size := 22, min_h := TOUCH_H) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = min_h
	b.add_theme_font_size_override("font_size", size)
	return b


## Bouton à bascule (filtre). Utiliser un ButtonGroup pour l'exclusivité.
static func chip(text: String, group: ButtonGroup = null) -> Button:
	var b := button(text, 20, 56)
	b.toggle_mode = true
	b.button_group = group
	b.custom_minimum_size.x = 96
	return b


## Choix par l'image : bouton carré à bascule, une vignette, sans texte.
static func image_chip(tex: Texture2D, group: ButtonGroup = null, side := 112) -> Button:
	var b := button("", 20, side)
	b.toggle_mode = true
	b.button_group = group
	b.custom_minimum_size = Vector2(side, side)
	b.icon = tex
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", side - 12)
	return b


## Mentions affichées à l'accueil, dans les Réglages et sur les écrans 3D.
const DISCLAIMER_AFFILIATION := "Application personnelle et indépendante, non affiliée à une fédération ni à une association d'arts martiaux, qui ne l'ont ni éditée ni validée. Elle aide à réviser et ne remplace pas l'enseignement du dojang."
const DISCLAIMER_SAFETY := "Sécurité : ces poses et mouvements sont des repères de révision, pas un cours. Ne t'entraîne que sous la conduite de ton enseignant, avec un sabre d'entraînement, dans un espace dégagé et après échauffement."


## Encadré discret (fond neutre, liseré doré) pour une mention.
static func note_box(text: String, size := 16) -> PanelContainer:
	var p := PanelContainer.new()
	var st := box(PANEL_2, 4, Color.TRANSPARENT, 12)
	st.border_width_left = 3
	st.border_color = GOLD.darkened(0.2)
	p.add_theme_stylebox_override("panel", st)
	p.add_child(label(text, size, MUTED, false, true))
	return p


## Avertissement de sécurité des écrans de poses et de coupes.
static func safety_note() -> PanelContainer:
	return note_box("⚠  " + DISCLAIMER_SAFETY, 15)


## Puce plus basse pour les filtres de liste (cible tactile ≥ 48 px logiques).
static func small_chip(text: String, group: ButtonGroup = null) -> Button:
	var b := chip(text, group)
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 17)
	return b


static func vbox(sep := 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func flow(sep := 10) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", sep)
	f.add_theme_constant_override("v_separation", sep)
	return f


static func panel(bg := PANEL, radius := 18, pad := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, radius, Color.TRANSPARENT, pad))
	return p


static func spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## Badge ambre « à vérifier » : affiché sur toute entrée verified:false.
static func badge_unverified(text := "à vérifier") -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(WARN_BG, 4, WARN.darkened(0.3), 6))
	p.add_child(label(text, 16, WARN, true))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Bandeau d'avertissement pleine largeur.
static func banner(text: String, size := 18) -> PanelContainer:
	var p := PanelContainer.new()
	var st := box(Color(WARN_BG, 0.9), 4, Color.TRANSPARENT, 14 if size >= 18 else 10)
	st.border_width_left = 4
	st.border_color = WARN.darkened(0.2)
	p.add_theme_stylebox_override("panel", st)
	p.add_child(label(text, size, WARN, false, true))
	return p


## Pastille de couleur de ceinture (bordée pour rester visible en blanc/noir).
static func swatch(color: Color, w := 44, h := 22) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(w, h)
	p.add_theme_stylebox_override("panel", box(color, 6, LINE.lightened(0.25), 0))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## Pastille d'une ceinture : une couleur, ou deux bandes pour les ceintures
## bicolores (rouge-bleu, rouge-noir : couleur_hex en haut, couleur2_hex en bas).
static func grade_swatch(g: Dictionary, w := 44, h := 22) -> Control:
	var top := Color(g.get("couleur_hex", "#888888"))
	if not g.has("couleur2_hex"):
		return swatch(top, w, h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.custom_minimum_size = Vector2(w, h)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 2:
		var p := Panel.new()
		p.custom_minimum_size = Vector2(w, h / 2.0)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := box(top if i == 0 else Color(g.couleur2_hex), 0, LINE.lightened(0.25), 0)
		if i == 0:
			st.corner_radius_top_left = 6
			st.corner_radius_top_right = 6
		else:
			st.corner_radius_bottom_left = 6
			st.corner_radius_bottom_right = 6
		p.add_theme_stylebox_override("panel", st)
		v.add_child(p)
	return v


## Ligne de liste cliquable : un Button qui contient une HBox de contenu.
static func row_button(content: Control, min_h := 76) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = min_h
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		m.add_theme_constant_override("margin_" + side, 18)
	m.add_child(content)
	b.add_child(m)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ignore_mouse(m)
	return b


static func ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children():
		ignore_mouse(c)


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


## Défilement vertical uniquement, contenu pleine largeur,
## au doigt même en partant d'un bouton (voir TouchScroll).
static func scroller(content: Control) -> ScrollContainer:
	var s := TouchScroll.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(content)
	return s

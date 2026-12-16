class_name DrillKit
extends RefCounted
## Morceaux d'interface communs aux exercices (quiz, écoute, compte).


## Barre du haut : bouton Arrêter, progression, texte à droite.
## Renvoie {bar, progress, label} pour mise à jour.
static func top_bar(on_quit: Callable) -> Dictionary:
	var bar := UiKit.hbox(12)
	var quit := UiKit.button("Arrêter", 18, 56)
	quit.custom_minimum_size.x = 120
	quit.pressed.connect(on_quit)
	bar.add_child(quit)
	var p := ProgressBar.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size.y = 12
	bar.add_child(p)
	var l := UiKit.label("", 20, UiKit.MUTED)
	bar.add_child(l)
	return {"bar": bar, "progress": p, "label": l}


## Carte d'énoncé : grand texte, sous-texte, badge éventuel.
static func prompt_card(text: String, sub: String, verified: bool, hint := "") -> PanelContainer:
	var p := UiKit.panel(UiKit.PANEL_2, 22, 24)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	if hint != "":
		v.add_child(centered(hint, 18, UiKit.MUTED))
	v.add_child(centered(text, 72 if text.length() <= 6 else 38, UiKit.TEXT, true))
	if sub != "":
		v.add_child(centered(sub, 26, UiKit.GOLD))
	if not verified:
		var c := CenterContainer.new()
		c.add_child(UiKit.badge_unverified())
		v.add_child(c)
	return p


static func listen_button(text: String, label := "▶  Écouter") -> Button:
	var b := UiKit.button(label, 20, 72)
	b.custom_minimum_size.x = 170
	b.pressed.connect(func(): Tts.speak(text))
	return b


static func centered(text: String, size: int, color: Color, bold := false) -> Label:
	var l := UiKit.label(text, size, color, bold, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Rangée de puces exclusives. options = [[valeur, libellé], …]
static func chip_row(options: Array, current: Variant, on_pick: Callable) -> HFlowContainer:
	var row := UiKit.flow()
	var g := ButtonGroup.new()
	for o in options:
		var c := UiKit.chip(o[1], g)
		c.button_pressed = o[0] == current
		c.pressed.connect(on_pick.bind(o[0]))
		row.add_child(c)
	return row


## Formulaire de réglage compact : zone défilante (en dernier recours) dans `host`.
## Le bouton de départ s'ajoute ensuite directement à `host`, hors défilement,
## pour rester toujours visible.
static func setup_form(host: Control) -> VBoxContainer:
	var c := UiKit.vbox(10)
	host.add_child(UiKit.scroller(c))
	return c


## Ligne de réglage : intitulé court à gauche, puces à droite (une ligne au lieu de deux).
static func option_row(title: String, row: Control) -> HBoxContainer:
	var h := UiKit.hbox(12)
	var l := UiKit.label(title, 18, UiKit.MUTED)
	l.custom_minimum_size = Vector2(110, 56)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(l)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(row)
	return h


## Nom court du grade actuel pour les puces (« blanche » plutôt que « Ceinture blanche »).
static func grade_short() -> String:
	var g := str(ContentDB.grade(ContentDB.current_grade_id()).get("fr", "")).to_lower()
	return g.trim_prefix("ceinture ")

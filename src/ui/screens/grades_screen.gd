extends Screen
## Progression des grades (keup / dan) : ordre, couleur, programme.


func _ready() -> void:
	add_header("Grades", "", "급과 단")
	var note := ContentDB.note_of("grades.json")
	if note != "":
		add_child(UiKit.label(note, 18, UiKit.MUTED, false, true))

	var list := UiKit.vbox(8)
	add_child(UiKit.scroller(list))
	var current := ContentDB.current_grade_id()
	for g in ContentDB.grades:
		var h := UiKit.hbox(16)
		var ord := UiKit.label(str(int(g.ordre)), 22, UiKit.MUTED)
		ord.custom_minimum_size.x = 28
		ord.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(ord)
		h.add_child(UiKit.grade_swatch(g, 64, 30))
		var names := UiKit.vbox(0)
		names.size_flags_horizontal = SIZE_EXPAND_FILL
		names.size_flags_vertical = SIZE_SHRINK_CENTER
		names.add_child(UiKit.label(g.fr, 24, UiKit.TEXT, g.id == current))
		names.add_child(UiKit.label(ContentDB.level_label(g), 16, UiKit.MUTED))
		h.add_child(names)
		if g.id == current:
			h.add_child(_tag("actuel", UiKit.GOLD))
		elif g.id == ContentDB.next_grade(current).get("id", ""):
			h.add_child(_tag("objectif", UiKit.OK))
		if not g.verified:
			h.add_child(UiKit.badge_unverified())
		var b := UiKit.row_button(h, 80)
		b.pressed.connect(func(): app.show_detail(Items.from_grade(g)))
		list.add_child(b)
	# Montre d'emblée le grade actuel (ce qu'il faut réviser).
	var cg := ContentDB.grade(current)
	if not cg.is_empty():
		app.show_detail(Items.from_grade(cg))


func _tag(text: String, color: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(color.darkened(0.7), 8, color.darkened(0.2), 6))
	p.add_child(UiKit.label(text, 16, color, true))
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	return p

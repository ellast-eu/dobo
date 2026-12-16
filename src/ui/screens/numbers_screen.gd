extends Screen
## Chiffres coréens : système natif et sino-coréen côte à côte.

var _list: VBoxContainer
var _mode := "both"  # both | native | sino


func _ready() -> void:
	add_header("Chiffres coréens", "", "숫자")
	# La note (natif / sino) est rappelée dans le détail de chaque nombre.
	var top := UiKit.hbox(12)
	var chips := UiKit.flow()
	chips.size_flags_horizontal = SIZE_EXPAND_FILL
	var group := ButtonGroup.new()
	for m in [["both", "Les deux"], ["native", "Natif"], ["sino", "Sino-coréen"]]:
		var c := UiKit.chip(m[1], group)
		c.button_pressed = m[0] == _mode
		c.pressed.connect(func():
			_mode = m[0]
			_fill())
		chips.add_child(c)
	top.add_child(chips)
	if ContentDB.numbers.any(func(n): return not n.verified):
		var legend := UiKit.hbox(6)
		legend.add_child(UiKit.badge_unverified("?"))
		legend.add_child(UiKit.label("à vérifier", 16, UiKit.WARN))
		legend.size_flags_vertical = SIZE_SHRINK_CENTER
		top.add_child(legend)
	add_child(top)

	_list = UiKit.vbox(8)
	add_child(UiKit.scroller(_list))
	_fill()


func _fill() -> void:
	UiKit.clear(_list)
	for n in ContentDB.numbers:
		var h := UiKit.hbox(14)
		var val := UiKit.label(str(int(n.value)), 28, UiKit.TEXT, true)
		val.custom_minimum_size.x = 48
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.size_flags_vertical = SIZE_SHRINK_CENTER
		h.add_child(val)
		if _mode != "sino":
			h.add_child(_cell(n.native))
		if _mode != "native":
			h.add_child(_cell(n.sino))
		if not n.verified:
			h.add_child(UiKit.badge_unverified("?"))
		var b := UiKit.row_button(h, 64)
		b.pressed.connect(func(): app.show_detail(Items.from_number(n)))
		_list.add_child(b)


func _cell(s: Dictionary) -> Control:
	var h := UiKit.hbox(10)
	h.size_flags_horizontal = SIZE_EXPAND_FILL
	h.size_flags_stretch_ratio = 1.0
	var ko := UiKit.label(s.hangeul, 26, UiKit.TEXT, true)
	ko.custom_minimum_size.x = 72
	ko.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(ko)
	var ro := UiKit.label(s.roman, 20, UiKit.GOLD)
	ro.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(ro)
	return h
